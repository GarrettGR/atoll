import QtQuick
import QtQuick.Layouts
import Quickshell.Bluetooth
import Quickshell.Services.UPower
import qs
import qs.components
import qs.services

// Status cluster: network, VPN, bluetooth, mode indicators, then
// brightness, volume and battery as progress rings. Connections that are up
// (Wi-Fi / Ethernet, VPN, a Bluetooth device) show in primary. The whole
// cluster opens the control center; scroll over the volume or brightness
// ring to change it (only over the ring, so a stray scroll across the bar
// doesn't change anything).
//
// The brightness ring is a nice-to-have: the bar shows it only when the
// island has room to spare (`showBrightness`), and drops it first when space
// runs short.
Rectangle {
    id: root

    required property string screenName
    property bool showBrightness: false
    // Width without the brightness ring, for the bar's space accounting
    // (independent of whether it's showing, so deciding to show it can't
    // feed back into the decision). Both terms animate together, so this
    // stays exact mid-slide.
    readonly property real baseWidth: implicitWidth - brightnessReveal.implicitWidth
    readonly property real brightnessWidth: Brightness.screen.available ? brightnessReveal.fullSize : 0

    readonly property var bt: Bluetooth.defaultAdapter
    readonly property bool btConnected: bt?.devices.values.some(d => d.connected) ?? false
    readonly property UPowerDevice battery: UPower.displayDevice
    readonly property bool hasBattery: battery.ready && battery.isLaptopBattery
    readonly property bool charging: battery.state === UPowerDeviceState.Charging || battery.state === UPowerDeviceState.FullyCharged || battery.state === UPowerDeviceState.PendingCharge
    readonly property bool open: UiState.panel === "controlCenter" && UiState.panelScreen === screenName

    implicitWidth: row.implicitWidth + 16
    // Taller than the bar row, like the media chip, so the open highlight
    // goes around the volume / battery rings instead of cutting through.
    implicitHeight: Config.icon.large
    radius: height / 2
    color: open ? Colors.m3secondaryContainer : "transparent"

    Behavior on color {
        CAnim {}
    }

    // Optional icons are wrapped in Reveal so toggling a mode slides the
    // neighbours over instead of snapping the whole row (spacing lives
    // inside each Reveal; see components/Reveal.qml).
    RowLayout {
        id: row

        anchors.centerIn: parent
        spacing: 0

        // Wi-Fi and Bluetooth show their off state (red, struck through,
        // like muted volume) rather than disappearing. They hide only in
        // airplane mode (the plane stands in for both) or when the radio
        // isn't there at all (a desktop, or the driver not loaded).
        Reveal {
            shown: Net.wired !== null || (Net.wifiDevice !== null && !Net.airplane)
            trailing: Config.gap.medium

            MaterialIcon {
                text: Net.icon
                fill: 1
                color: Net.connected ? Colors.m3primary : !Net.wifiEnabled ? Colors.m3error : Colors.m3onSurfaceVariant
            }
        }
        Reveal {
            shown: Vpn.active.length > 0 || Vpn.busy
            trailing: Config.gap.medium

            MaterialIcon {
                text: "vpn_lock"
                fill: 1
                color: Vpn.active.length ? Colors.m3primary : Colors.m3onSurfaceVariant

                // Pulse while connecting (e.g. waiting on the SSO window).
                SequentialAnimation on opacity {
                    running: Vpn.busy && Vpn.active.length === 0
                    loops: Animation.Infinite
                    alwaysRunToEnd: true

                    NumberAnimation {
                        to: 0.35
                        duration: 600
                    }
                    NumberAnimation {
                        to: 1
                        duration: 600
                    }
                }
            }
        }
        Reveal {
            shown: root.bt !== null && !Net.airplane
            trailing: Config.gap.medium

            MaterialIcon {
                text: !root.bt?.enabled ? "bluetooth_disabled" : root.btConnected ? "bluetooth_connected" : "bluetooth"
                color: !root.bt?.enabled ? Colors.m3error : root.btConnected ? Colors.m3primary : Colors.m3onSurfaceVariant
            }
        }
        Reveal {
            shown: Net.airplane
            trailing: Config.gap.medium

            MaterialIcon {
                text: "flight"
                fill: 1
                color: Colors.m3tertiary
            }
        }
        Reveal {
            shown: UiState.dnd
            trailing: Config.gap.medium

            MaterialIcon {
                text: "do_not_disturb_on"
                fill: 1
                color: Colors.m3tertiary
            }
        }
        Reveal {
            shown: UiState.caffeine
            trailing: Config.gap.medium

            MaterialIcon {
                text: "coffee"
                fill: 1
                color: Colors.m3tertiary
            }
        }
        Reveal {
            id: brightnessReveal

            shown: root.showBrightness && Brightness.screen.available
            trailing: Config.gap.medium

            CircularProgress {
                id: brightnessRing

                value: Brightness.screen.level
                icon: "light_mode"
                iconColor: Colors.m3onSurface
            }
        }
        CircularProgress {
            id: volumeRing

            value: Audio.muted ? 0 : Audio.volume
            icon: Audio.icon
            iconColor: Audio.muted ? Colors.m3error : Colors.m3onSurface
        }
        Reveal {
            shown: root.hasBattery
            leading: Config.gap.medium

            CircularProgress {
                value: root.battery.percentage
                icon: root.charging ? "bolt" : root.battery.percentage <= 0.15 ? "priority_high" : ""
                fillColor: root.charging ? Colors.m3tertiary : root.battery.percentage <= 0.15 ? Colors.m3error : Colors.m3primary
                iconColor: fillColor

                StyledText {
                    anchors.centerIn: parent
                    visible: parent.icon === ""
                    text: Math.round(root.battery.percentage * 100)
                    font.pixelSize: 9
                    font.weight: Font.DemiBold
                }
            }
        }
    }

    StateLayer {
        // None while open: the drop-down card stacks above the bar's popups.
        tooltip: root.open ? "" : (() => {
            const lines = [];
            if (Net.wired || Net.wifiDevice)
                lines.push(Net.wired ? "Ethernet" : Net.activeWifi ? `Wi-Fi: ${Net.activeWifi.name} (${Math.round(Net.activeWifi.signalStrength * 100)}%)` : Net.name);
            if (Vpn.active.length)
                lines.push("VPN: " + Vpn.active.map(c => c.name).join(", "));
            if (root.bt && !Net.airplane)
                lines.push("Bluetooth: " + (!root.bt.enabled ? "off" : root.btConnected ? root.bt.devices.values.filter(d => d.connected).map(d => d.name).join(", ") : "on"));
            if (Net.airplane)
                lines.push("Airplane mode is on");
            if (UiState.dnd)
                lines.push("Do not disturb is on");
            if (UiState.caffeine)
                lines.push("Caffeine: staying awake");
            if (Brightness.screen.available)
                lines.push(`Brightness: ${Math.round(Brightness.screen.level * 100)}%`);
            lines.push(Audio.muted ? "Volume: muted" : `Volume: ${Math.round(Audio.volume * 100)}%`);
            if (root.hasBattery)
                lines.push(`Battery: ${Math.round(root.battery.percentage * 100)}%` + (root.charging ? ", charging" : root.battery.timeToEmpty > 0 ? `, ${Metrics.duration(root.battery.timeToEmpty)} left` : ""));
            lines.push("Click for controls · scroll over a ring to adjust " + (brightnessReveal.shown ? "volume / brightness" : "volume"));
            return lines.join("\n");
        })()
        onClicked: UiState.togglePanel("controlCenter", root.screenName)
        onWheel: wheel => {
            const step = wheel.angleDelta.y > 0 ? 0.05 : -0.05;
            const over = ring => ring.contains(mapToItem(ring, wheel.x, wheel.y));
            if (over(volumeRing))
                Audio.setVolume(Audio.volume + step);
            else if (brightnessReveal.shown && over(brightnessRing))
                Brightness.screen.set(Brightness.screen.level + step);
        }
    }
}
