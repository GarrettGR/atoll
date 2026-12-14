import QtQuick
import QtQuick.Layouts
import Quickshell.Services.UPower
import qs
import qs.components
import qs.services

// Battery at a glance: a large glyph filled to the charge level, percentage,
// state with time remaining, power draw, health, and (with Prometheus) the
// last 6 hours of charge. Hidden on machines without a laptop battery.
Rectangle {
    id: root

    readonly property UPowerDevice dev: UPower.displayDevice
    readonly property real level: dev.percentage
    readonly property bool charging: dev.state === UPowerDeviceState.Charging || dev.state === UPowerDeviceState.PendingCharge
    readonly property bool full: dev.state === UPowerDeviceState.FullyCharged
    readonly property bool low: !charging && level <= 0.15
    readonly property color accent: charging || full ? Colors.m3tertiary : low ? Colors.m3error : Colors.m3primary
    property var history: []
    // The battery's own output: from Prometheus when available (refreshed
    // every few seconds), else UPower's EnergyRate, which UPower only
    // refreshes every 30 s. Either way this is power at the battery, which
    // reads ~10% above the SMC's "Total System Power" in the metrics panel.
    readonly property real watts: !isNaN(Metrics.batteryPower) ? Math.abs(Metrics.batteryPower) : Math.abs(dev.changeRate)

    function stateText(): string {
        if (full)
            return "Fully charged";
        if (charging)
            return "Charging" + (dev.timeToFull > 0 ? "  ·  full in " + Metrics.duration(dev.timeToFull) : "");
        if (dev.state === UPowerDeviceState.Discharging)
            return dev.timeToEmpty > 0 ? Metrics.duration(dev.timeToEmpty) + " left" : "On battery";
        return "Plugged in, not charging";
    }

    // Refresh the history whenever the card is shown (the control center
    // opens), rather than polling in the background.
    function loadHistory() {
        Metrics.range('max(node_power_supply_capacity{power_supply=~".*battery.*"})', 6 * 3600, 120, v => root.history = v);
    }

    Layout.fillWidth: true
    visible: dev.ready && dev.isLaptopBattery
    implicitHeight: 96
    radius: Config.radius.large
    color: Colors.layer
    clip: true

    onVisibleChanged: if (visible) loadHistory()
    Component.onCompleted: loadHistory()

    Tooltip {
        text: "Power measured at the battery; reads ~10% above the system power in the metrics panel" + (root.history.length > 1 ? "\nGraph: charge over the last 6 hours" : "")
    }

    // Charge history, faint, behind the content.
    Sparkline {
        anchors.fill: parent
        anchors.topMargin: 36
        values: root.history
        max: 100
        color: root.accent
        opacity: 0.6
        visible: root.history.length > 1
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 16
        anchors.rightMargin: 16
        spacing: 16

        // Battery glyph.
        Item {
            implicitWidth: 64
            implicitHeight: 34

            Rectangle {
                id: body

                width: 58
                height: parent.height
                radius: 9
                color: "transparent"
                border.color: Colors.alpha(Colors.m3onSurface, 0.35)
                border.width: 2

                Rectangle {
                    x: 4
                    y: 4
                    height: parent.height - 8
                    width: Math.max(height * 0.4, (parent.width - 8) * Math.max(0, Math.min(1, root.level)))
                    radius: 5
                    color: root.accent

                    Behavior on width {
                        Anim {}
                    }
                    Behavior on color {
                        CAnim {}
                    }
                }
                MaterialIcon {
                    anchors.centerIn: parent
                    visible: root.charging || root.full
                    text: "bolt"
                    fill: 1
                    size: 22
                    color: Colors.m3onSurface
                    style: Text.Outline
                    styleColor: Colors.alpha(Colors.m3surface, 0.6)
                }
            }
            // Terminal nub.
            Rectangle {
                anchors.left: body.right
                anchors.leftMargin: 2
                anchors.verticalCenter: body.verticalCenter
                width: 4
                height: 12
                radius: 2
                color: Colors.alpha(Colors.m3onSurface, 0.35)
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0

            RowLayout {
                spacing: 8

                StyledText {
                    text: Math.round(root.level * 100) + "%"
                    font.pixelSize: Config.font.headline + 4
                    font.weight: Font.Medium
                    font.features: ({
                            tnum: 1
                        })
                }
                StyledText {
                    Layout.alignment: Qt.AlignBaseline
                    text: root.stateText()
                    color: root.low ? Colors.m3error : Colors.m3onSurfaceVariant
                }
            }
            StyledText {
                Layout.fillWidth: true
                font.pixelSize: Config.font.small
                color: Colors.m3onSurfaceVariant
                text: {
                    const parts = [];
                    if (root.watts > 0.1)
                        parts.push(root.charging ? "charging at " + root.watts.toFixed(1) + " W" : root.full ? root.watts.toFixed(1) + " W" : root.watts.toFixed(1) + " W from battery");
                    if (root.dev.energyCapacity > 0)
                        parts.push(root.dev.energy.toFixed(1) + " of " + root.dev.energyCapacity.toFixed(1) + " Wh");
                    if (root.dev.healthSupported)
                        parts.push(Math.round(root.dev.healthPercentage) + "% health");
                    return parts.join("  ·  ");
                }
            }
        }
    }
}
