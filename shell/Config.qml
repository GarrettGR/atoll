pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Per-host values injected by Nix via ~/.config/atoll/settings.json
// (nix/hm-module.nix), plus the shell's design tokens. JsonAdapter defaults
// apply when the file is absent (e.g. `qs -p` from a checkout).
Singleton {
    id: root

    readonly property string fontSans: json.fontSans
    readonly property string fontMono: json.fontMono
    readonly property string fontIcon: json.fontIcon
    readonly property int barHeight: json.barHeight
    // Qt time format for clock-style times (bar, calendar, notifications).
    readonly property string timeFormat: json.use24Hour ? "HH:mm" : "h:mm AP"
    readonly property string timeFormatSeconds: json.use24Hour ? "HH:mm:ss" : "h:mm:ss AP"
    readonly property var notches: json.notches
    readonly property var workspaceIcons: json.workspaceIcons
    readonly property var commands: json.commands
    readonly property bool hasLauncher: (commands.launcher ?? []).length > 0
    readonly property string colorsPath: json.colorsPath
    readonly property var trayHidden: json.trayHidden
    // Background opacity of floating surfaces (popouts, toasts, OSD,
    // prompts); Hyprland blurs what shows through (see layer_rule).
    readonly property real panelOpacity: json.panelOpacity
    // Background opacity of the bar islands (also blurred).
    readonly property real barOpacity: json.barOpacity
    // Opacity of neutral surfaces inside those (Colors.layer*).
    readonly property real layerOpacity: json.layerOpacity
    // System metrics (services/Metrics.qml); empty URL disables them.
    readonly property string prometheusUrl: json.prometheusUrl
    // For a Prometheus holding several hosts: the `instance` every query is
    // limited to (empty: no filter), and the rate window to use instead of
    // the built-in 10-30 s ones, which need samples every few seconds.
    readonly property string prometheusInstance: json.prometheusInstance
    readonly property string rateWindow: json.rateWindow
    readonly property string grafanaUrl: json.grafanaUrl
    readonly property var cpuClusters: json.cpuClusters

    // ---- Design tokens -------------------------------------------------
    readonly property QtObject font: QtObject {
        readonly property int small: 11
        readonly property int body: 13
        readonly property int title: 15
        readonly property int headline: 22
    }
    readonly property QtObject icon: QtObject {
        readonly property int small: 16
        readonly property int body: 18
        readonly property int large: 22
    }
    readonly property QtObject radius: QtObject {
        readonly property int small: 8
        readonly property int medium: 16
        readonly property int large: 24
        readonly property int full: 999
    }
    readonly property QtObject gap: QtObject {
        readonly property int edge: 6      // island to screen edge
        readonly property int notch: 8     // island to notch edge
        readonly property int inset: 3     // island to top/bottom of bar
        readonly property int small: 4
        readonly property int medium: 8
        readonly property int large: 12
        readonly property int panel: 16
    }
    // M3 motion: emphasized-decelerate for entering, standard for state changes.
    readonly property QtObject anim: QtObject {
        readonly property int fast: 150
        readonly property int normal: 250
        readonly property int slow: 400
        readonly property list<real> emphasized: [0.05, 0.7, 0.1, 1, 1, 1]
        readonly property list<real> standard: [0.2, 0, 0, 1, 1, 1]
        readonly property list<real> exit: [0.3, 0, 0.8, 0.15, 1, 1]
    }

    // The screen that hosts single-instance surfaces (OSD, notification
    // popups, the Bluetooth pairing prompt). In order: the first entry of
    // `primaryOutputs` that's connected, the notched panel, the first
    // screen. Re-evaluated on hotplug, so unplugging the preferred monitor
    // falls back to the next one and plugging it back in moves them back.
    readonly property ShellScreen primaryScreen: {
        const screens = Quickshell.screens;
        for (const want of json.primaryOutputs) {
            const match = screens.find(s => matchesOutput(s, want));
            if (match)
                return match;
        }
        return screens.find(s => notches[s.name]) ?? screens[0] ?? null;
    }

    // An entry of `primaryOutputs` names a screen by connector ("DP-1"),
    // model ("SAMSUNG") or serial number. The model and serial don't change
    // when the monitor moves to another port; the connector name can.
    function matchesOutput(screen: ShellScreen, want: string): bool {
        return want !== "" && (screen.name === want || screen.model === want || screen.serialNumber === want);
    }

    function notchFor(screenName: string): var {
        return root.notches[screenName] ?? null;
    }

    FileView {
        path: (Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config") + "/atoll/settings.json"
        watchChanges: true
        onFileChanged: reload()
        printErrors: false

        JsonAdapter {
            id: json

            property string fontSans: "Rubik"
            property string fontMono: "JetBrainsMono Nerd Font Mono"
            property string fontIcon: "Material Symbols Rounded"
            property int barHeight: 34
            property bool use24Hour: true
            property var notches: ({})
            property var primaryOutputs: []
            property var workspaceIcons: ({})
            // Nix points this at the build-time palette ("stylix" source) or
            // the matugen output in the cache ("wallpaper" source).
            property string colorsPath: (Quickshell.env("XDG_CACHE_HOME") || Quickshell.env("HOME") + "/.cache") + "/atoll/colors.json"
            property var trayHidden: ["nm-applet"]
            property real panelOpacity: 0.66
            property real barOpacity: 0.66
            property real layerOpacity: 0.6
            property string prometheusUrl: ""
            property string prometheusInstance: ""
            property string rateWindow: ""
            property string grafanaUrl: ""
            property var cpuClusters: []
            property var commands: ({
                    launcher: [],
                    audioMixer: ["pavucontrol"],
                    networkEditor: ["nm-connection-editor"],
                    nmcli: "nmcli",
                    ip: "ip",
                    brightnessctl: "brightnessctl",
                    // lumen CLI, for per-output brightness; "" without it.
                    lumen: "",
                    lock: ["loginctl", "lock-session"],
                    logout: ["uwsm", "stop"],
                    suspend: ["systemctl", "suspend"],
                    reboot: ["systemctl", "reboot"],
                    poweroff: ["systemctl", "poweroff"]
                })
        }
    }
}
