# Home half of Atoll: the QML config, its systemd unit, the Material 3
# palette, and a settings.json with everything Nix-derived.
#
# The QML in ../shell stays pure source: per-host values reach it through
# ~/.config/atoll/settings.json (incl. the palette file's path), both
# watched at runtime. So ../shell can be symlinked from a checkout
# (liveConfigPath) for hot reload, or run with `nix run` / `qs -p shell`
# without building anything.
#
# Stylix is optional: when present it supplies the palette seed, monospace
# font and icon theme defaults.
self: {
  config,
  lib,
  pkgs,
  osConfig ? {},
  ...
}: let
  cfg = config.programs.atoll;
  pal = cfg.palette;
  cacheDir = "${config.xdg.cacheHome}/atoll";
  stylix = config.stylix or {};
  stylixColors = config.lib.stylix.colors or null;

  # matugen JSON → flat {c_<role>: "#rrggbb"}. The c_ prefix exists because
  # QML's JsonAdapter can't hold properties named like on<Signal> handlers.
  flattenPalette = ''.colors | map_values(.dark.color) | with_entries(.key |= "c_" + .)'';
  matugenArgs = "--mode dark --type ${pal.scheme} --json hex --dry-run";

  # "seed" source: the palette is a pure function of the seed, so build it
  # once at evaluation time instead of running a service.
  seedPalette = pkgs.runCommand "quickshell-palette.json" {} ''
    ${lib.getExe pkgs.matugen} color hex ${lib.escapeShellArg pal.seed} ${matugenArgs} \
      | ${lib.getExe pkgs.jq} '${flattenPalette}' > $out
  '';

  # "wallpaper" source: regenerate whenever the wallpaper symlink changes.
  # Writes atomically so the shell's file watcher never sees a partial file.
  # pipefail and the size check: a failed matugen run (or one whose output
  # jq can't read) must leave the previous palette in place, not an empty one.
  wallpaperMatugen = pkgs.writeShellScript "atoll-matugen" ''
    set -euo pipefail
    img=$(${pkgs.coreutils}/bin/readlink -f ${lib.escapeShellArg pal.wallpaperPath}) || exit 0
    [ -f "$img" ] || exit 0
    ${pkgs.coreutils}/bin/mkdir -p ${cacheDir}
    # --source-color-index 0: matugen otherwise prompts for a choice when an
    # image has several candidate colors, and there's no terminal here.
    ${lib.getExe pkgs.matugen} image "$img" ${matugenArgs} --source-color-index 0 \
      | ${lib.getExe pkgs.jq} -e '${flattenPalette}' > ${cacheDir}/colors.json.tmp
    [ -s ${cacheDir}/colors.json.tmp ] || exit 1
    ${pkgs.coreutils}/bin/mv ${cacheDir}/colors.json.tmp ${cacheDir}/colors.json
  '';

  btAgent = pkgs.writers.writePython3 "quickshell-bt-agent" {
    libraries = ps: [ps.dbus-python ps.pygobject3];
    # The protocol docstring and a couple of long lines are deliberate.
    flakeIgnore = ["E501" "W503"];
  } (builtins.readFile ../scripts/bt-agent.py);

  settings = {
    fontSans = "Rubik";
    fontMono = cfg.fonts.monospace;
    fontIcon = "Material Symbols Rounded";
    barHeight = 34;
    use24Hour = cfg.clock.use24Hour;
    inherit (cfg) notches primaryOutputs trayHidden workspaceIcons;
    colorsPath =
      if pal.source == "seed"
      then "${seedPalette}"
      else "${cacheDir}/colors.json";
    # Translucent surfaces; Hyprland blurs behind them (layer_rule below).
    panelOpacity = cfg.opacity.panels;
    barOpacity = cfg.opacity.bar;
    layerOpacity = cfg.opacity.layers;
    prometheusUrl = lib.optionalString cfg.metrics.enable cfg.metrics.prometheusUrl;
    prometheusInstance = lib.optionalString (cfg.metrics.instance != null) cfg.metrics.instance;
    rateWindow = lib.optionalString (cfg.metrics.rateWindow != null) cfg.metrics.rateWindow;
    grafanaUrl = lib.optionalString (cfg.metrics.enable && cfg.metrics.grafanaUrl != null) cfg.metrics.grafanaUrl;
    cpuClusters = lib.mapAttrsToList (name: cpus: {inherit name cpus;}) cfg.metrics.cpuClusters;
    # Absolute store paths so nothing depends on the systemd unit's PATH.
    commands =
      cfg.session
      // {
        inherit (cfg) launcher;
        audioMixer = [(lib.getExe' pkgs.lxqt.pavucontrol-qt "pavucontrol-qt")];
        networkEditor = [(lib.getExe' pkgs.networkmanagerapplet "nm-connection-editor")];
        nmcli = lib.getExe' pkgs.networkmanager "nmcli";
        # Default routes, to tell which connection carries traffic.
        ip = lib.getExe' pkgs.iproute2 "ip";
        brightnessctl = lib.getExe pkgs.brightnessctl;
        # Per-output brightness, when lumen's Home Manager module is enabled
        # (github:GarrettGR/lumen); see shell/services/Brightness.qml.
        lumen = lib.optionalString (config.services.lumen.enable or false) (lib.getExe config.services.lumen.package);
        # BlueZ pairing agent the shell runs as a child (see bt-agent.py).
        btAgent = "${btAgent}";
      };
  };

  settingsFile = pkgs.writeText "atoll-settings.json" (builtins.toJSON settings);

  shellSrc = ../shell;
  configDir =
    if cfg.liveConfigPath == null
    then shellSrc
    else config.lib.file.mkOutOfStoreSymlink cfg.liveConfigPath;

  # The QML uses APIs that first shipped in this release (WindowManager
  # windowsets, MPRIS shuffle/loop support flags, ...).
  minQuickshell = "0.3.2";

  hypr = config.wayland.windowManager.hyprland;
  command = lib.types.listOf lib.types.str;
in {
  options.programs.atoll = {
    enable = lib.mkEnableOption "Atoll, the Quickshell desktop shell (bar, control center, notifications, OSD)";

    package = lib.mkOption {
      type = lib.types.package;
      default = self.packages.${pkgs.stdenv.hostPlatform.system}.quickshell;
      defaultText = lib.literalExpression "atoll.packages.\${system}.quickshell";
      description = ''
        Quickshell to run the shell with. Defaults to the one from this
        flake's nixpkgs input, i.e. whatever the shell was last tested
        against (or your nixpkgs, if you make that input follow yours).
      '';
    };

    liveConfigPath = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      example = "/home/me/src/atoll/shell";
      description = ''
        Absolute path to the QML sources in a working checkout. When set,
        ~/.config/quickshell/atoll is an out-of-store symlink to it, so QML
        edits hot-reload without a home-manager switch. When null, the
        sources are copied into the store (reproducible, but every change
        needs a rebuild).
      '';
    };

    notches = lib.mkOption {
      type = lib.types.attrsOf (lib.types.submodule {
        options = {
          width = lib.mkOption {
            type = lib.types.ints.positive;
            description = "Width of the notch cutout in logical pixels.";
          };
          height = lib.mkOption {
            type = lib.types.ints.positive;
            description = "Height of the notch cutout in logical pixels; the bar on this output is exactly this tall.";
          };
        };
      });
      default = {};
      example = {
        "eDP-1" = {
          width = 185;
          height = 32;
        };
      };
      description = ''
        Display notches keyed by output name. On a listed output the bar
        fills the strip beside the notch and keeps its islands clear of the
        middle `width` pixels; that output also hosts the OSD and
        notification popups.
      '';
    };

    primaryOutputs = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [];
      example = ["SAMSUNG" "DP-1"];
      description = ''
        Where the single-instance surfaces go (notification popups, the OSD,
        the Bluetooth pairing prompt), in order of preference. Each entry is
        an output's connector name (`DP-1`), model or serial number, as
        `hyprctl monitors` shows them; model and serial survive the monitor
        moving to another port. The first connected match wins. With none
        connected, the notched output from `notches` is used, else the first
        output. The bar itself shows on every output either way.
      '';
    };

    launcher = lib.mkOption {
      type = lib.types.nullOr command;
      default = null;
      example = ["wofi" "--show" "drun"];
      description = ''
        App launcher command. When set, the bar shows a launcher button at
        its left end that runs it. Null leaves the button out.
      '';
    };

    workspaceIcons = lib.mkOption {
      type = lib.types.attrsOf lib.types.str;
      default = {};
      example = {
        browser = "public";
        terminal = "terminal";
      };
      description = ''
        Material Symbols icon names for named workspaces. Numbered
        workspaces show their number, and so do named ones without an icon.
      '';
    };

    trayHidden = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [];
      example = ["nm-applet"];
      description = "Tray items to hide, by StatusNotifierItem id.";
    };

    session = lib.mkOption {
      type = lib.types.submodule {
        options = {
          lock = lib.mkOption {
            type = command;
            default = ["loginctl" "lock-session"];
            description = "Lock the screen (via the session's idle daemon, e.g. hypridle).";
          };
          logout = lib.mkOption {
            type = command;
            default = ["loginctl" "terminate-user" config.home.username];
            defaultText = lib.literalExpression ''["loginctl" "terminate-user" config.home.username]'';
            example = ["uwsm" "stop"];
            description = "End the session.";
          };
          suspend = lib.mkOption {
            type = command;
            default = ["systemctl" "suspend"];
            description = "Suspend.";
          };
          reboot = lib.mkOption {
            type = command;
            default = ["systemctl" "reboot"];
            description = "Reboot.";
          };
          poweroff = lib.mkOption {
            type = command;
            default = ["systemctl" "poweroff"];
            description = "Power off.";
          };
        };
      };
      default = {};
      description = "Commands behind the control center's power menu.";
    };

    clock.use24Hour = lib.mkOption {
      type = lib.types.bool;
      default = true;
      example = false;
      description = "24-hour time (13:05) in the clock, calendar and notifications; false for 12-hour (1:05 PM).";
    };

    fonts.monospace = lib.mkOption {
      type = lib.types.str;
      default = stylix.fonts.monospace.name or "monospace";
      defaultText = lib.literalExpression ''config.stylix.fonts.monospace.name or "monospace"'';
      description = "Monospace font family (numbers in the metrics panel and similar).";
    };

    iconTheme = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = stylix.icons.dark or null;
      defaultText = lib.literalExpression "config.stylix.icons.dark or null";
      description = "Icon theme for tray, notification and window icons (QS_ICON_THEME). Null uses Quickshell's default.";
    };

    palette = {
      source = lib.mkOption {
        type = lib.types.enum ["seed" "wallpaper"];
        default = "seed";
        description = ''
          Where the Material 3 palette comes from.
          - "seed": generated at build time from `seed` (the Stylix accent
            by default), so the shell matches the rest of the system and is
            stable.
          - "wallpaper": regenerated at runtime from `wallpaperPath`
            whenever it changes. Warm photos yield amber/brown palettes.
        '';
      };
      seed = lib.mkOption {
        type = lib.types.str;
        default =
          if stylixColors != null
          then "#${stylixColors.base0E}"
          else "#6750a4";
        defaultText = lib.literalExpression ''"#''${config.lib.stylix.colors.base0E}" with Stylix, else Material's baseline "#6750a4"'';
        description = "Seed color for the \"seed\" source.";
      };
      scheme = lib.mkOption {
        type = lib.types.enum ["scheme-content" "scheme-expressive" "scheme-fidelity" "scheme-fruit-salad" "scheme-monochrome" "scheme-neutral" "scheme-rainbow" "scheme-tonal-spot" "scheme-vibrant"];
        default = "scheme-tonal-spot";
        description = "Material 3 scheme variant used to derive the palette from the source color.";
      };
      wallpaperPath = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        example = lib.literalExpression ''"''${config.xdg.cacheHome}/awww-current"'';
        description = "Symlink to the current wallpaper, watched in \"wallpaper\" mode (it must be replaced, e.g. `ln -sfn`, when the wallpaper changes).";
      };
    };

    metrics = let
      prom = osConfig.services.prometheus or {};
      grafana = osConfig.services.grafana or {};
    in {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = prom.enable or false;
        defaultText = lib.literalExpression "osConfig.services.prometheus.enable";
        description = "Show the bar's system-metrics chip and panel, fed by a Prometheus server (node_exporter, plus the asahi-gpu exporter if present).";
      };
      prometheusUrl = lib.mkOption {
        type = lib.types.str;
        default = "http://127.0.0.1:${toString (prom.port or 9090)}";
        description = "Prometheus HTTP API base URL.";
      };
      instance = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        example = "laptop";
        description = "Limit every query to this `instance` label, for a Prometheus that holds several hosts (e.g. a central one this machine remote-writes to). null: no filter, for a local Prometheus.";
      };
      rateWindow = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        example = "1m";
        description = "Window for every rate() in place of the built-in 10-30 s ones, which assume samples every second or so. Use at least twice the scrape interval (e.g. \"1m\" for 15 s scrapes); null keeps the built-in windows.";
      };
      grafanaUrl = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default =
          if grafana.enable or false
          then "http://127.0.0.1:${toString grafana.settings.server.http_port}"
          else null;
        description = "Opened by the panel's \"open in Grafana\" button; null hides it.";
      };
      cpuClusters = lib.mkOption {
        type = lib.types.attrsOf lib.types.str;
        default = {};
        example = {
          Efficiency = "[0-3]";
          Performance = "[4-9]|1[01]";
        };
        description = "Named CPU clusters as regexes over node_exporter's `cpu` label, shown as per-cluster usage/frequency.";
      };
    };

    opacity = {
      bar = lib.mkOption {
        type = lib.types.numbers.between 0 1;
        default = 0.66;
        description = "Background opacity of the bar islands.";
      };
      panels = lib.mkOption {
        type = lib.types.numbers.between 0 1;
        default = 0.66;
        description = "Background opacity of floating surfaces: drop-downs, notifications, OSD, prompts.";
      };
      layers = lib.mkOption {
        type = lib.types.numbers.between 0 1;
        default = 0.6;
        description = ''
          Opacity of the neutral surfaces inside those (cards, inactive
          tiles, slider tracks). They cover most of a panel, so without this
          the panel only looks translucent at its edges.
        '';
      };
    };

    hyprland = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = hypr.enable && (hypr.configType or null) == "lua";
        defaultText = lib.literalExpression ''wayland.windowManager.hyprland.enable && configType == "lua"'';
        description = ''
          Add Hyprland layer rules (blur behind the shell's surfaces, no
          compositor animation on them) and the control-center keybind.
          Written for Home Manager's Lua Hyprland config.
        '';
      };
      controlCenterBind = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = "SUPER + N";
        description = "Keybind that toggles the control center; null for none.";
      };
    };
  };

  config = lib.mkIf cfg.enable (lib.mkMerge [
    {
      assertions = [
        {
          assertion = lib.versionAtLeast (lib.getVersion cfg.package) minQuickshell;
          message = "programs.atoll needs Quickshell >= ${minQuickshell}; package is ${lib.getVersion cfg.package}.";
        }
        {
          assertion = pal.source != "wallpaper" || pal.wallpaperPath != null;
          message = "programs.atoll.palette.source = \"wallpaper\" needs palette.wallpaperPath.";
        }
      ];

      # This shell replaces a bar and a notification daemon. It owns
      # org.freedesktop.Notifications, and only one daemon can.
      programs.waybar.enable = lib.mkForce false;
      services.dunst.enable = lib.mkForce false;

      programs.quickshell = {
        enable = true;
        inherit (cfg) package;
        configs.atoll = configDir;
        activeConfig = "atoll";
        systemd.enable = true;
      };

      xdg.configFile."atoll/settings.json".source = settingsFile;

      systemd.user.services.quickshell = {
        Unit.X-Restart-Triggers = [
          "${settingsFile}"
          "${btAgent}"
          (lib.optionalString (cfg.liveConfigPath == null) "${shellSrc}")
        ];
        Service.Environment = lib.optional (cfg.iconTheme != null) "QS_ICON_THEME=${cfg.iconTheme}";
      };
    }

    (lib.mkIf cfg.hyprland.enable {
      wayland.windowManager.hyprland.settings = {
        bind = lib.optional (cfg.hyprland.controlCenterBind != null) {
          _args = [
            cfg.hyprland.controlCenterBind
            (lib.generators.mkLuaInline ''hl.dsp.exec_cmd("qs -c atoll ipc call controlCenter toggle")'')
          ];
        };
        layer_rule = [
          # The shell animates its own surfaces (slide-outs, toasts, OSD);
          # Hyprland's layersIn/layersOut fade would stack on top of that.
          {
            name = "quickshell-no-anim";
            match.namespace = "^quickshell-.*$";
            no_anim = true;
          }
          # Frosted floating surfaces. ignore_alpha keeps the blur to the
          # drawn card: the popout window is a full-screen, fully
          # transparent click-catcher, which would otherwise blur the whole
          # screen.
          {
            name = "quickshell-blur";
            match.namespace = "^quickshell-(bar|popout|notifications|osd|bt-pairing)$";
            blur = true;
            ignore_alpha = 0.05;
          }
        ];
      };
    })

    (lib.mkIf (pal.source == "wallpaper") {
      # Regenerate at login and whenever the wallpaper symlink is replaced.
      systemd.user.services.quickshell-matugen = {
        Unit.Description = "Generate Material 3 palette from the wallpaper";
        Service = {
          Type = "oneshot";
          ExecStart = "${wallpaperMatugen}";
        };
        Install.WantedBy = ["graphical-session.target"];
      };
      systemd.user.paths.quickshell-matugen = {
        Unit.Description = "Watch the wallpaper symlink for palette regeneration";
        Path.PathChanged = pal.wallpaperPath;
        Install.WantedBy = ["default.target"];
      };
    })
  ]);
}
