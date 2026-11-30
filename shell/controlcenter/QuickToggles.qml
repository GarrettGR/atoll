import QtQuick
import QtQuick.Layouts
import Quickshell.Bluetooth
import qs
import qs.components
import qs.services

ColumnLayout {
    id: root

    // Which detail list is open: "", "wifi", "bt" or "vpn".
    property string expanded: ""
    readonly property var bt: Bluetooth.defaultAdapter
    readonly property var btConnected: bt?.devices.values.filter(d => d.connected) ?? []

    Layout.fillWidth: true
    // Gaps live in the Reveals below, so a list opening/closing (or growing
    // as scan results arrive) slides smoothly instead of popping.
    spacing: 0

    GridLayout {
        Layout.fillWidth: true
        columns: 2
        columnSpacing: Config.gap.medium
        rowSpacing: Config.gap.medium
        uniformCellWidths: true

        Tile {
            icon: Net.icon
            label: "Wi-Fi"
            sublabel: Net.name
            active: Net.wifiEnabled
            tooltip: Net.wifiEnabled ? "Turn Wi-Fi off" : "Turn Wi-Fi on"
            expandTooltip: root.expanded === "wifi" ? "Hide networks" : "Show networks"
            expandable: Net.wifiDevice !== null
            expanded: root.expanded === "wifi"
            onToggled: Net.setWifiEnabled(!Net.wifiEnabled)
            onExpandToggled: root.expanded = root.expanded === "wifi" ? "" : "wifi"
        }
        Tile {
            icon: root.btConnected.length ? "bluetooth_connected" : root.bt?.enabled ? "bluetooth" : "bluetooth_disabled"
            label: "Bluetooth"
            tooltip: root.bt?.enabled ? "Turn Bluetooth off" : "Turn Bluetooth on"
            expandTooltip: root.expanded === "bt" ? "Hide devices" : "Show devices and pair new ones"
            sublabel: !root.bt ? "Unavailable" : !root.bt.enabled ? "Off" : root.btConnected.length ? root.btConnected.map(d => d.name).join(", ") : "On"
            active: root.bt?.enabled ?? false
            expandable: root.bt !== null
            expanded: root.expanded === "bt"
            onToggled: if (root.bt) root.bt.enabled = !root.bt.enabled
            onExpandToggled: root.expanded = root.expanded === "bt" ? "" : "bt"
        }
        Tile {
            icon: Vpn.icon
            label: "VPN"
            tooltip: !Vpn.available ? "No VPN profiles" : Vpn.active.length || Vpn.busy ? "Disconnect VPN" : "Connect " + Vpn.preferred.name
            expandTooltip: root.expanded === "vpn" ? "Hide VPN profiles" : "Show VPN profiles"
            sublabel: Vpn.available ? Vpn.summary : "No profiles"
            active: Vpn.active.length > 0
            expandable: true
            expanded: root.expanded === "vpn"
            onToggled: Vpn.available ? Vpn.toggleDefault() : (root.expanded = "vpn")
            onExpandToggled: root.expanded = root.expanded === "vpn" ? "" : "vpn"
        }
        // Airplane mode, Do not disturb and Caffeine share one tile slot as
        // icon-only toggles.
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: Config.gap.medium
            uniformCellSizes: true

            MiniToggle {
                icon: "flight"
                active: Net.airplane
                // Two lines each. On: state and how to undo it, then what it's
                // doing. Off: state, then what clicking does.
                tooltip: Net.airplane ? "Airplane mode: on · click to turn off\nWi-Fi and Bluetooth are off" : "Airplane mode: off\nClick to turn Wi-Fi and Bluetooth off"
                onToggled: Net.setAirplane(!Net.airplane)
            }
            MiniToggle {
                icon: UiState.dnd ? "do_not_disturb_on" : "do_not_disturb_off"
                active: UiState.dnd
                tooltip: UiState.dnd ? "Do not disturb: on · click to turn off\nOnly critical notifications pop up" : "Do not disturb: off\nClick to only let critical notifications pop up"
                onToggled: UiState.dnd = !UiState.dnd
            }
            MiniToggle {
                icon: "coffee"
                active: UiState.caffeine
                tooltip: UiState.caffeine ? "Caffeine: on · click to turn off\nThe screen won't dim, lock or sleep" : "Caffeine: off\nClick to keep the screen awake"
                onToggled: UiState.caffeine = !UiState.caffeine
            }
        }
    }

    Reveal {
        vertical: true
        shown: root.expanded === "wifi"
        leading: Config.gap.medium
        Layout.fillWidth: true

        WifiList {}
    }
    Reveal {
        vertical: true
        shown: root.expanded === "bt"
        leading: Config.gap.medium
        Layout.fillWidth: true

        BluetoothList {}
    }
    Reveal {
        vertical: true
        shown: root.expanded === "vpn"
        leading: Config.gap.medium
        Layout.fillWidth: true

        VpnList {}
    }

    // Icon-only toggle, styled like a Tile (same height, radius and colors).
    component MiniToggle: Rectangle {
        id: mini

        property string icon
        property bool active: false
        property string tooltip: ""

        signal toggled

        Layout.fillWidth: true
        implicitHeight: 60
        radius: Config.radius.medium + 4
        color: active ? Colors.m3primary : Colors.layerHigh

        Behavior on color {
            CAnim {}
        }

        MaterialIcon {
            anchors.centerIn: parent
            text: mini.icon
            size: Config.icon.large
            fill: mini.active ? 1 : 0
            color: mini.active ? Colors.m3onPrimary : Colors.m3onSurfaceVariant
        }
        StateLayer {
            color: mini.active ? Colors.m3onPrimary : Colors.m3onSurface
            tooltip: mini.tooltip
            onClicked: mini.toggled()
        }
    }
}
