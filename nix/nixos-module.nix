# System half of Atoll: services it reads and its fonts. Optional, but
# without it you need UPower and the fonts from elsewhere, and the metrics
# panel's "CPU by process" list stays empty.
#
#   - UPower (Quickshell.Services.UPower talks to upowerd over D-Bus).
#   - Material Symbols (icons) and Rubik (UI text).
#   - proc-cpu-exporter, wherever Prometheus runs: per-process CPU time for
#     the metrics panel. Lives here rather than in a system config because
#     its metric names are part of the shell's contract (ProcessList.qml
#     queries them); see scripts/proc-cpu-exporter.py for why not
#     process-exporter.
{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.programs.atoll;
  procExporter = pkgs.writers.writePython3Bin "proc-cpu-exporter" {
    libraries = ps: [ps.prometheus-client];
    flakeIgnore = ["E501" "E203"];
  } (builtins.readFile ../scripts/proc-cpu-exporter.py);
in {
  options.programs.atoll = {
    enable = lib.mkEnableOption "the system services and fonts the Atoll shell uses";
    procExporter = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = config.services.prometheus.enable;
        defaultText = lib.literalExpression "config.services.prometheus.enable";
        description = "Run the per-process CPU exporter and add it to Prometheus' scrape targets.";
      };
      port = lib.mkOption {
        type = lib.types.port;
        default = 9843;
        description = "Port the exporter listens on (127.0.0.1 only).";
      };
    };
  };

  config = lib.mkIf cfg.enable (lib.mkMerge [
    {
      services.upower.enable = true;

      fonts.packages = with pkgs; [
        material-symbols # icon font (variable: FILL/wght/opsz axes)
        rubik # UI text
      ];
    }

    (lib.mkIf cfg.procExporter.enable {
      systemd.services.proc-cpu-exporter = {
        description = "Prometheus exporter for per-process CPU time";
        wantedBy = ["multi-user.target"];
        serviceConfig = {
          ExecStart = "${procExporter}/bin/proc-cpu-exporter --listen-address 127.0.0.1 --port ${toString cfg.procExporter.port}";
          Restart = "on-failure";
          # /proc/<pid>/stat is world-readable; nothing else is needed.
          DynamicUser = true;
          CapabilityBoundingSet = [""];
          NoNewPrivileges = true;
          ProtectHome = true;
          ProtectSystem = "strict";
          PrivateDevices = true;
          RestrictAddressFamilies = ["AF_INET" "AF_INET6"];
        };
      };
      services.prometheus.scrapeConfigs = [
        {
          job_name = "proc-cpu";
          # Reads every /proc/<pid>/stat (~10 ms per scrape, ~1% of a core at
          # 1 s). Short-lived processes are credited via their parents either
          # way (see the exporter); 1 s keeps more of them under their own
          # names and the panel responsive.
          scrape_interval = "1s";
          static_configs = [{targets = ["127.0.0.1:${toString cfg.procExporter.port}"];}];
        }
      ];
    })
  ]);
}
