pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell.Bluetooth
import qs
import qs.components
import qs.services

// Paired devices (click: connect/disconnect, trash: forget) and, while
// scanning, nearby unpaired devices (click: pair → trust → connect).
// Passkey/confirmation prompts come from BtAgent via PairingPrompt.
Rectangle {
    id: root

    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property var all: adapter?.devices.values ?? []
    readonly property var paired: all.filter(d => d.paired).sort((a, b) => b.connected - a.connected || a.name.localeCompare(b.name))
    // Unnamed devices advertise only their address; they're rarely what
    // you're looking for, so hide them.
    readonly property var nearby: all.filter(d => !d.paired && d.name && d.name.replace(/-/g, ":") !== d.address).sort((a, b) => a.name.localeCompare(b.name))
    // Addresses we started pairing from here; finish them off once paired.
    property var pairingRequested: []

    function iconFor(i: string): string {
        return i.includes("headset") || i.includes("headphone") ? "headphones" : i.includes("audio") ? "speaker" : i.includes("phone") ? "smartphone" : i.includes("mouse") ? "mouse" : i.includes("keyboard") ? "keyboard" : i.includes("game") ? "sports_esports" : i.includes("computer") ? "computer" : "bluetooth";
    }
    function pair(d: BluetoothDevice) {
        pairingRequested = [...pairingRequested, d.address];
        d.pair();
    }

    Layout.fillWidth: true
    implicitHeight: col.implicitHeight + 16
    radius: Config.radius.medium
    color: Colors.layer

    // Whether the user asked this list to scan. Not adapter.discovering: that
    // is true while any program scans (LibrePods does so continuously), and
    // BlueZ won't let us stop a scan someone else started.
    property bool scanning: false
    // Whether the running discovery is ours to stop. Quickshell ignores a
    // start while the adapter is already discovering.
    property bool ownsDiscovery: false

    function startOwnDiscovery() {
        if (adapter.discovering)
            return;
        ownsDiscovery = true;
        adapter.discovering = true;
    }
    function setScanning(on: bool) {
        if (on === scanning || (on && !adapter?.enabled))
            return;
        scanning = on;
        if (on) {
            startOwnDiscovery();
        } else if (ownsDiscovery) {
            ownsDiscovery = false;
            if (adapter)
                adapter.discovering = false;
        }
    }

    // Scan only on request, and only while the list is on screen.
    onVisibleChanged: if (!visible) setScanning(false)

    Connections {
        target: root.adapter

        function onEnabledChanged() {
            if (!root.adapter.enabled)
                root.setScanning(false);
        }
        // The other program's scan we were relying on ended: start our own.
        function onDiscoveringChanged() {
            if (root.scanning && !root.ownsDiscovery)
                root.startOwnDiscovery();
        }
    }

    ColumnLayout {
        id: col

        anchors.fill: parent
        anchors.margins: 8
        spacing: 2

        RowLayout {
            Layout.fillWidth: true
            Layout.leftMargin: 8

            StyledText {
                Layout.fillWidth: true
                text: !root.adapter?.enabled ? "Bluetooth is off" : root.paired.length ? "Paired devices" : "No paired devices"
                font.weight: Font.Medium
                color: Colors.m3onSurfaceVariant
            }
            // Scan toggle.
            Rectangle {
                visible: root.adapter?.enabled ?? false
                implicitWidth: scanRow.implicitWidth + 20
                implicitHeight: 30
                radius: height / 2
                color: root.scanning ? Colors.m3primary : Colors.layerHigh

                Behavior on color {
                    CAnim {}
                }

                RowLayout {
                    id: scanRow

                    anchors.centerIn: parent
                    spacing: 4

                    MaterialIcon {
                        text: "radar"
                        size: Config.icon.small
                        color: root.scanning ? Colors.m3onPrimary : Colors.m3onSurfaceVariant

                        RotationAnimator on rotation {
                            running: root.scanning
                            from: 0
                            to: 360
                            duration: 2000
                            loops: Animation.Infinite
                            onRunningChanged: if (!running) parent.rotation = 0
                        }
                    }
                    StyledText {
                        text: root.scanning ? "Scanning" : "Scan"
                        font.pixelSize: Config.font.small
                        color: root.scanning ? Colors.m3onPrimary : Colors.m3onSurfaceVariant
                    }
                }
                StateLayer {
                    tooltip: root.scanning ? "Stop scanning" : "Scan for nearby devices to pair"
                    onClicked: root.setScanning(!root.scanning)
                }
            }
        }

        Repeater {
            model: root.adapter?.enabled ? root.paired : []

            delegate: DeviceRow {
                required property BluetoothDevice modelData

                device: modelData
                trailing: "delete"
                confirmTrailing: true
                onClicked: modelData.connected ? modelData.disconnect() : modelData.connect()
                onTrailingClicked: modelData.forget()
            }
        }

        StyledText {
            Layout.fillWidth: true
            Layout.leftMargin: 8
            Layout.topMargin: 8
            Layout.bottomMargin: 2
            visible: root.scanning
            text: root.nearby.length ? "Available devices" : "Looking for devices…"
            font.weight: Font.Medium
            color: Colors.m3onSurfaceVariant
        }

        Repeater {
            model: root.scanning ? root.nearby : []

            delegate: DeviceRow {
                required property BluetoothDevice modelData

                device: modelData
                trailing: modelData.pairing ? "" : "add_link"
                onClicked: modelData.pairing ? modelData.cancelPair() : root.pair(modelData)
                onTrailingClicked: root.pair(modelData)
            }
        }
    }

    // Once a device we asked to pair is paired, trust it (so it can
    // reconnect on its own) and connect.
    Instantiator {
        model: root.pairingRequested

        delegate: Connections {
            required property string modelData

            target: root.all.find(d => d.address === modelData) ?? null

            function onPairedChanged() {
                if (!target.paired)
                    return;
                target.trusted = true;
                target.connect();
                root.pairingRequested = root.pairingRequested.filter(a => a !== modelData);
            }
            function onPairingChanged() {
                // Pairing failed/cancelled: stop tracking it.
                if (!target.pairing && !target.paired)
                    root.pairingRequested = root.pairingRequested.filter(a => a !== modelData);
            }
        }
    }

    component DeviceRow: Rectangle {
        id: row

        required property BluetoothDevice device
        property string trailing: ""
        // Destructive trailing actions (forget) need a second click within 3 s.
        property bool confirmTrailing: false
        property bool armed: false
        readonly property bool busy: device.pairing || device.state === BluetoothDeviceState.Connecting || device.state === BluetoothDeviceState.Disconnecting

        signal clicked
        signal trailingClicked

        Layout.fillWidth: true
        implicitHeight: 40
        radius: Config.radius.small + 4
        color: device.connected ? Colors.m3secondaryContainer : "transparent"

        StateLayer {
            tooltip: row.device.pairing ? "Pairing… click to cancel" : !row.device.paired ? "Click to pair" : row.device.connected ? "Click to disconnect" : "Click to connect"
            onClicked: row.clicked()
        }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 10
            anchors.rightMargin: 4
            spacing: Config.gap.medium

            MaterialIcon {
                text: root.iconFor(row.device.icon)
                fill: row.device.connected ? 1 : 0
                color: row.device.connected ? Colors.m3onSecondaryContainer : Colors.m3onSurfaceVariant
            }
            StyledText {
                Layout.fillWidth: true
                text: row.device.name
                color: row.device.connected ? Colors.m3onSecondaryContainer : Colors.m3onSurface
            }
            StyledText {
                visible: row.device.batteryAvailable
                text: Math.round(row.device.battery * 100) + "%"
                font.pixelSize: Config.font.small
                color: Colors.m3onSurfaceVariant
            }
            StyledText {
                visible: row.device.pairing
                text: "Pairing…"
                font.pixelSize: Config.font.small
                color: Colors.m3primary
            }
            BusyIndicator {
                visible: row.busy
                running: visible
                implicitWidth: 18
                implicitHeight: 18
            }
            IconButton {
                visible: row.trailing !== "" && !row.busy
                size: 30
                iconSize: Config.icon.small
                icon: row.armed ? "delete_forever" : row.trailing
                tooltip: row.trailing === "add_link" ? "Pair" : row.armed ? "Click again to forget this device" : "Forget this device"
                toggled: row.armed
                toggledColor: Colors.m3error
                toggledIconColor: Colors.m3onError
                iconColor: row.device.connected ? Colors.m3onSecondaryContainer : Colors.m3onSurfaceVariant
                onClicked: {
                    if (row.confirmTrailing && !row.armed) {
                        row.armed = true;
                        disarm.restart();
                    } else {
                        row.armed = false;
                        row.trailingClicked();
                    }
                }
            }
        }

        Timer {
            id: disarm

            interval: 3000
            onTriggered: row.armed = false
        }
    }
}
