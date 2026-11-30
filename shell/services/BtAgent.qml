pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Io
import qs

// Runs bt-agent.py (see ../bt-agent.py) as a child process and exposes the
// request currently awaiting the user. One request at a time; BlueZ
// serializes pairing anyway.
//
// request: { id, type, device, address, passkey?, entered?, uuid? }
//   type ∈ confirm | authorize | authorize-service   → accept() / reject()
//          pin-request | passkey-request            → accept(value) / reject()
//          display-passkey | display-pin            → informational; reject() cancels pairing
Singleton {
    id: root

    property var request: null
    property bool ready: false
    property string lastError: ""

    function respond(ok: bool, value: string) {
        if (!request)
            return;
        if (request.id > 0)
            proc.write(JSON.stringify({
                id: request.id,
                ok: ok,
                value: value ?? ""
            }) + "\n");
        else if (!ok)
            // Display-only prompt: "Cancel" aborts the pairing itself.
            Bluetooth.devices.values.find(d => d.address === request.address)?.cancelPair();
        request = null;
    }
    function accept(value: string) {
        respond(true, value);
    }
    function reject() {
        respond(false, "");
    }

    // Absent in `qs -p` dev runs without settings.json; pairing then just
    // falls back to BlueZ's no-agent behaviour. Started imperatively: with
    // separate `running`/`command` bindings, `running` flipped true while
    // `command` still held the old (empty) value. Gated on construction
    // because agentPath can change before the Process below exists.
    readonly property string agentPath: Config.commands.btAgent ?? ""
    property bool constructed: false

    function restart() {
        proc.running = false;
        if (agentPath === "")
            return;
        proc.command = [agentPath];
        proc.running = true;
    }

    onAgentPathChanged: if (constructed) restart()

    Component.onCompleted: {
        constructed = true;
        restart();
    }

    Process {
        id: proc

        stdinEnabled: true

        stdout: SplitParser {
            onRead: line => {
                let msg;
                try {
                    msg = JSON.parse(line);
                } catch (e) {
                    return;
                }
                switch (msg.type) {
                case "ready":
                    root.ready = true;
                    break;
                case "error":
                    root.lastError = msg.message;
                    break;
                case "cancel":
                case "released":
                    root.request = null;
                    break;
                default:
                    root.request = msg;
                }
            }
        }

        onExited: code => {
            root.ready = false;
            root.request = null;
            // Respawn after a crash (e.g. bluetoothd restarted).
            if (code !== 0)
                respawn.start();
        }
    }

    Timer {
        id: respawn

        interval: 5000
        onTriggered: proc.running = true
    }

    // A display prompt ends when the device finishes pairing.
    Connections {
        target: root.request && root.request.type.startsWith("display") ? Bluetooth.devices.values.find(d => d.address === root.request.address) ?? null : null

        function onPairedChanged() {
            if (root.request?.type.startsWith("display"))
                root.request = null;
        }
    }
}
