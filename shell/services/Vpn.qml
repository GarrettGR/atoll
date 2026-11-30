pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs

// NetworkManager VPN / WireGuard profiles via nmcli (Quickshell.Networking
// doesn't cover VPNs). State refreshes on `nmcli monitor` events rather than
// polling.
//
// Authentication is NOT handled here: `nmcli connection up` makes
// NetworkManager ask the registered secret agent, which is nm-applet. That's
// what launches the VPN plugin's auth dialog (e.g. openconnect's SAML/SSO
// webview and any follow-up password prompt), so nm-applet must stay
// running; hide just its tray icon with `trayHidden = ["nm-applet"]`.
Singleton {
    id: root

    // [{ name, uuid, type, state, timestamp }]; state: "" | activating |
    // activated | deactivating; timestamp: NetworkManager's last successful
    // activation (Unix seconds, 0 = never).
    property var connections: []
    readonly property var active: connections.filter(c => c.state === "activated")
    readonly property bool available: connections.length > 0
    readonly property bool busy: pendingUuid !== "" || connections.some(c => c.state === "activating" || c.state === "deactivating")
    property string pendingUuid: ""
    // What the tile connects: the profile NetworkManager last connected
    // (persists across restarts, unlike remembering it here); ties, e.g.
    // all never used, go to nmcli's order (active first, then by name).
    readonly property var preferred: connections.length ? connections.reduce((best, c) => c.timestamp > best.timestamp ? c : best) : null
    property string lastError: ""

    readonly property string nmcli: Config.commands.nmcli ?? "nmcli"

    readonly property string icon: active.length ? "vpn_lock" : busy ? "vpn_key" : "vpn_key_off"
    readonly property string summary: {
        if (lastError)
            return "Failed";
        const c = connections.find(c => c.state === "activating");
        if (c)
            return "Connecting to " + c.name + "…";
        if (active.length)
            return active.map(c => c.name).join(", ");
        return "Off";
    }

    function up(c: var) {
        lastError = "";
        pendingUuid = c.uuid;
        // Generous wait: the SSO + Duo + second prompt is interactive.
        action.exec([nmcli, "--wait", "300", "connection", "up", "uuid", c.uuid]);
    }
    function down(c: var) {
        lastError = "";
        pendingUuid = c.uuid;
        action.exec([nmcli, "connection", "down", "uuid", c.uuid]);
    }
    function toggle(c: var) {
        if (c.state === "activated" || c.state === "activating")
            down(c);
        else
            up(c);
    }
    // Tile click: disconnect everything, or connect the preferred profile.
    function toggleDefault() {
        if (active.length || busy) {
            for (const c of connections.filter(c => c.state !== ""))
                down(c);
        } else if (available) {
            up(preferred);
        }
    }
    function refresh() {
        lister.exec([nmcli, "-t", "-f", "NAME,UUID,TYPE,STATE,TIMESTAMP", "connection", "show"]);
    }

    // nmcli -t escapes ':' and '\\' inside fields with a backslash. (A
    // lookbehind split would be neater, but QML's JS engine doesn't apply
    // it: the split returns the whole line.)
    function splitTerse(line: string): var {
        const fields = [""];
        for (let i = 0; i < line.length; i++) {
            const ch = line[i];
            if (ch === "\\" && i + 1 < line.length)
                fields[fields.length - 1] += line[++i];
            else if (ch === ":")
                fields.push("");
            else
                fields[fields.length - 1] += ch;
        }
        return fields;
    }

    // `nmcli` can change while the singleton's properties are still being
    // initialized (settings.json loading), before the Process children
    // below exist, so only (re)start once construction is done.
    property bool constructed: false

    function start() {
        monitor.exec([nmcli, "monitor"]);
        refresh();
    }

    onNmcliChanged: if (constructed) start()

    Component.onCompleted: {
        constructed = true;
        start();
    }

    Process {
        id: lister

        stdout: StdioCollector {
            onStreamFinished: {
                // Empty when a refresh was superseded (process killed);
                // keep the current list rather than flashing "No profiles".
                if (text === "")
                    return;
                root.connections = text.split("\n").filter(l => l).map(root.splitTerse).filter(f => f[2] === "vpn" || f[2] === "wireguard").map(f => ({
                            name: f[0],
                            uuid: f[1],
                            type: f[2],
                            state: f[3] ?? "",
                            timestamp: Number(f[4]) || 0
                        }));
            }
        }
    }

    // Every NM state change prints a line; coalesce bursts into one refresh.
    Process {
        id: monitor

        stdout: SplitParser {
            onRead: debounce.restart()
        }
        onExited: respawn.start()
    }

    Timer {
        id: debounce

        interval: 200
        onTriggered: root.refresh()
    }
    Timer {
        id: respawn

        interval: 5000
        onTriggered: monitor.exec([root.nmcli, "monitor"])
    }

    Process {
        id: action

        stderr: StdioCollector {
            id: actionErr
        }
        onExited: code => {
            if (code !== 0) {
                // e.g. "Error: Connection activation failed: … secrets …"
                const lines = actionErr.text.trim().split("\n");
                root.lastError = lines[lines.length - 1] || "nmcli exited with " + code;
            }
            root.pendingUuid = "";
            root.refresh();
        }
    }
}
