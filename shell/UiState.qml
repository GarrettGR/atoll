pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Shared UI state, plus the IPC surface for keybinds:
//   qs -c atoll ipc call controlCenter toggle
//   qs -c atoll ipc call calendar toggle
//   qs -c atoll ipc call metrics toggle
//   qs -c atoll ipc call dnd toggle
Singleton {
    id: root

    // Which drop-down panel is open ("", "controlCenter", "calendar",
    // "metrics", "media") and on which output (the bar that was clicked).
    property string panel: ""
    property string panelScreen: ""
    readonly property bool controlCenterOpen: panel === "controlCenter"

    property bool dnd: false
    property bool caffeine: false

    function togglePanel(name: string, screenName: string) {
        if (panel === name && panelScreen === screenName) {
            panel = "";
        } else {
            panelScreen = screenName;
            panel = name;
        }
    }
    function closePanel() {
        panel = "";
    }

    // From a keybind there's no clicked bar: reuse the open panel's screen,
    // else the primary one.
    function toggleFromIpc(name: string) {
        togglePanel(name, panel !== "" ? panelScreen : (Config.primaryScreen?.name ?? ""));
    }

    IpcHandler {
        target: "controlCenter"

        function toggle(): void {
            root.toggleFromIpc("controlCenter");
        }
        function close(): void {
            root.closePanel();
        }
    }

    IpcHandler {
        target: "calendar"

        function toggle(): void {
            root.toggleFromIpc("calendar");
        }
    }

    IpcHandler {
        target: "metrics"

        // Nothing to show without Prometheus (the bar hides its chip too).
        function toggle(): void {
            if ((Config.prometheusUrl ?? "") !== "")
                root.toggleFromIpc("metrics");
        }
    }

    IpcHandler {
        target: "media"

        function toggle(): void {
            root.toggleFromIpc("media");
        }
    }

    IpcHandler {
        target: "dnd"

        function toggle(): void {
            root.dnd = !root.dnd;
        }
    }
}
