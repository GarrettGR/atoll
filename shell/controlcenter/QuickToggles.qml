import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Bluetooth
import qs
import qs.components
import qs.services

ColumnLayout {
    id: root

    // Which detail list is open: "", "wifi", "eth", "bt" or "vpn".
    property string expanded: ""
    readonly property var bt: Bluetooth.defaultAdapter
    readonly property var btConnected: bt?.devices.values.filter(d => d.connected) ?? []

    Layout.fillWidth: true
    // Gaps live in the Reveals below, so a list opening/closing (or growing
    // as scan results arrive) slides smoothly instead of popping.
    spacing: 0

    // Cards only for hardware that's there (Wi-Fi, Ethernet, Bluetooth); VPN
    // always, since with no profiles it's how you add one. The small toggles
    // share one card slot, or the whole last row when the cards leave it
    // empty, each toggle widening to fill it.
    readonly property int cardCount: (wifiTile.visible ? 1 : 0) + (ethernetTile.visible ? 1 : 0) + (btTile.visible ? 1 : 0) + 1

    GridLayout {
        Layout.fillWidth: true
        columns: 2
        columnSpacing: Config.gap.medium
        rowSpacing: Config.gap.medium
        uniformCellWidths: true

        Tile {
            id: wifiTile

            visible: Net.wifiDevice !== null
            icon: Net.wifiIcon
            label: "Wi-Fi"
            sublabel: Net.wifiStatus
            active: Net.wifiEnabled
            tooltip: Net.wifiEnabled ? "Turn Wi-Fi off" : "Turn Wi-Fi on"
            expandTooltip: root.expanded === "wifi" ? "Hide networks" : "Show networks"
            expandable: true
            expanded: root.expanded === "wifi"
            onToggled: Net.setWifiEnabled(!Net.wifiEnabled)
            onExpandToggled: root.expanded = root.expanded === "wifi" ? "" : "wifi"
        }
        // One adapter: click connects / disconnects it, the gear opens the
        // connection editor. Several: click or the chevron lists them, each
        // with its own toggle.
        Tile {
            id: ethernetTile

            readonly property var dev: Net.ethernet
            readonly property bool several: Net.ethernetDevices.length > 1

            visible: dev !== null
            icon: "lan"
            label: "Ethernet"
            sublabel: !dev ? "" : several ? (Net.ethernetConnected.length ? Net.ethernetConnected.length + " of " + Net.ethernetDevices.length + " connected" : "None connected") : Net.deviceStatus(dev)
            active: Net.ethernetConnected.length > 0
            tooltip: !dev ? "" : several ? (root.expanded === "eth" ? "Hide adapters" : "Show adapters") : dev.connected ? "Disconnect " + Net.deviceLabel(dev) : dev.hasLink ? "Connect " + Net.deviceLabel(dev) : "No cable plugged in"
            expandable: true
            expanded: root.expanded === "eth"
            actionIcon: several ? "" : "settings"
            expandTooltip: several ? (root.expanded === "eth" ? "Hide adapters" : "Show adapters") : "Network settings"
            onToggled: {
                if (several)
                    root.expanded = root.expanded === "eth" ? "" : "eth";
                else if (dev && (dev.connected || dev.hasLink))
                    Net.setDeviceConnected(dev, !dev.connected);
            }
            onExpandToggled: {
                if (several) {
                    root.expanded = root.expanded === "eth" ? "" : "eth";
                } else {
                    UiState.closePanel();
                    Quickshell.execDetached(Config.commands.networkEditor);
                }
            }
        }
        Tile {
            id: btTile

            visible: root.bt !== null
            icon: root.btConnected.length ? "bluetooth_connected" : root.bt?.enabled ? "bluetooth" : "bluetooth_disabled"
            label: "Bluetooth"
            tooltip: root.bt?.enabled ? "Turn Bluetooth off" : "Turn Bluetooth on"
            expandTooltip: root.expanded === "bt" ? "Hide devices" : "Show devices and pair new ones"
            sublabel: !root.bt ? "" : !root.bt.enabled ? "Off" : root.btConnected.length ? root.btConnected.map(d => d.name).join(", ") : "On"
            active: root.bt?.enabled ?? false
            expandable: true
            expanded: root.expanded === "bt"
            onToggled: if (root.bt) root.bt.enabled = !root.bt.enabled
            onExpandToggled: root.expanded = root.expanded === "bt" ? "" : "bt"
        }
        Tile {
            icon: Vpn.icon
            label: "VPN"
            tooltip: !Vpn.available ? "No VPN profiles · click to add one" : Vpn.active.length || Vpn.busy ? "Disconnect VPN" : "Connect " + (Vpn.preferred?.name ?? "VPN")
            expandTooltip: root.expanded === "vpn" ? "Hide VPN profiles" : "Show VPN profiles"
            sublabel: Vpn.available ? Vpn.summary : "No profiles"
            active: Vpn.active.length > 0
            expandable: true
            expanded: root.expanded === "vpn"
            onToggled: Vpn.available ? Vpn.toggleDefault() : (root.expanded = "vpn")
            onExpandToggled: root.expanded = root.expanded === "vpn" ? "" : "vpn"
        }
        // Airplane mode (only with a radio to turn off), Do not disturb and
        // Caffeine as icon-only toggles in one slot; the full last row when
        // an even number of cards would otherwise leave it half empty.
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.columnSpan: root.cardCount % 2 === 0 ? 2 : 1
            spacing: Config.gap.medium
            uniformCellSizes: true

            MiniToggle {
                visible: Net.wifiDevice !== null || root.bt !== null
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
        shown: root.expanded === "eth" && ethernetTile.several
        leading: Config.gap.medium
        Layout.fillWidth: true

        EthernetList {}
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
