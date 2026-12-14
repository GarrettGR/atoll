pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.UPower
import qs
import qs.components
import qs.services

// System utilization at a glance; Grafana for everything else.
ColumnLayout {
    id: root

    readonly property UPowerDevice battery: UPower.displayDevice
    // UPower's state when available, else the sign of the battery's power
    // reading (negative = supplying the system). Not named "onBattery":
    // QML reads on<Capital> names as signal handlers and they stay false.
    readonly property bool upowerBattery: battery.ready && battery.isLaptopBattery
    readonly property bool discharging: upowerBattery ? battery.state === UPowerDeviceState.Discharging : Metrics.batteryPower < -0.5
    readonly property bool charging: upowerBattery ? battery.state === UPowerDeviceState.Charging : Metrics.batteryPower > 0.5
    readonly property bool hasEstimate: battery.ready && battery.isLaptopBattery && battery.timeToEmpty > 0

    spacing: Config.gap.large

    // Header. The Grafana button is pinned to the right edge (in line with
    // the cards below) rather than laid out after the text, so it doesn't
    // shift as the uptime / load line changes length.
    Item {
        Layout.fillWidth: true
        Layout.preferredWidth: 420
        implicitHeight: Math.max(headerText.implicitHeight, grafana.height)

        ColumnLayout {
            id: headerText

            anchors.left: parent.left
            anchors.right: grafana.visible ? grafana.left : parent.right
            anchors.leftMargin: 4
            anchors.rightMargin: Config.gap.medium
            anchors.verticalCenter: parent.verticalCenter
            spacing: 0

            StyledText {
                text: "System"
                font.pixelSize: Config.font.headline
                font.weight: Font.Medium
            }
            StyledText {
                Layout.fillWidth: true
                text: Metrics.reachable ? `Up ${Metrics.duration(Metrics.uptime)}  ·  load ${isNaN(Metrics.load1) ? "–" : Metrics.load1.toFixed(2)}` : "Prometheus unreachable"
                font.pixelSize: Config.font.small
                color: Metrics.reachable ? Colors.m3onSurfaceVariant : Colors.m3error

                Tooltip {
                    text: Metrics.reachable ? "Time since boot  ·  load: runnable tasks, averaged over the last minute" : "No answer from " + (Metrics.url || "Prometheus (prometheusUrl isn't set)")
                }
            }
        }
        IconButton {
            id: grafana

            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            visible: (Config.grafanaUrl ?? "") !== ""
            size: 34
            icon: "open_in_new"
            tooltip: "Open Grafana"
            baseColor: Colors.layerHigh
            onClicked: {
                UiState.closePanel();
                Qt.openUrlExternally(Config.grafanaUrl);
            }
        }
    }

    GridLayout {
        Layout.fillWidth: true
        columns: 2
        columnSpacing: Config.gap.medium
        rowSpacing: Config.gap.medium
        uniformCellWidths: true

        StatCard {
            icon: "memory"
            label: "CPU"
            tooltip: "Share of all cores in use" + (Metrics.clusters.length ? "\n" + Metrics.clusters.map(c => `${c.name}: ${Metrics.pct(c.util)}`).join("\n") : "") + (isNaN(Metrics.cpuFreq) ? "" : "\nHighest clock: " + Metrics.hz(Metrics.cpuFreq)) + "\nGraph: last 10 minutes"
            value: Metrics.pct(Metrics.cpu)
            detail: Metrics.clusters.length ? Metrics.clusters.map(c => `${c.name[0]} ${Metrics.pct(c.util)}`).join("  ·  ") : Metrics.hz(Metrics.cpuFreq)
            history: Metrics.history.cpu
            historyMax: 1
        }
        StatCard {
            icon: "memory_alt"
            label: "Memory"
            tooltip: "RAM in use (not counting reclaimable cache)" + (Metrics.swapUsed > 0 ? `\nSwap: ${Metrics.bytes(Metrics.swapUsed)}` : "") + "\nGraph: last 10 minutes"
            value: Metrics.pct(Metrics.memUsed / Metrics.memTotal)
            detail: `${Metrics.bytes(Metrics.memUsed)} of ${Metrics.bytes(Metrics.memTotal)}` + (Metrics.swapUsed > 0 ? `  ·  swap ${Metrics.bytes(Metrics.swapUsed)}` : "")
            history: Metrics.history.mem
            historyMax: 1
            accent: Colors.m3tertiary
        }
        // GPU and power are optional (no GPU exporter, no SMC sensors); when
        // only one shows, it takes the whole row instead of leaving a hole.
        StatCard {
            id: gpuCard

            visible: !isNaN(Metrics.gpu) || !isNaN(Metrics.gpuPower)
            Layout.columnSpan: powerCard.visible ? 1 : 2
            icon: "developer_board"
            label: "GPU"
            tooltip: "Busiest GPU engine's share of time (Asahi fdinfo)\nClock and average power from the GPU firmware\nGraph: last 10 minutes"
            value: Metrics.pct(Metrics.gpu)
            // P-state 0 maps to 0 Hz in the exporter's table: powered but idle.
            detail: (isNaN(Metrics.gpuFreq) || Metrics.gpuFreq <= 0 ? "idle" : Metrics.hz(Metrics.gpuFreq)) + "  ·  " + Metrics.watts(Metrics.gpuPower)
            history: Metrics.history.gpu
            historyMax: 1
            accent: Colors.m3secondary
        }
        StatCard {
            id: powerCard

            visible: !isNaN(Metrics.sysPower) || !isNaN(Metrics.batteryPower)
            Layout.columnSpan: gpuCard.visible ? 1 : 2
            icon: root.discharging ? "battery_5_bar" : "bolt"
            // SMC "Total System Power": what the system's rails draw. The
            // battery's own output (battery card) reads ~10% higher.
            label: "System power"
            tooltip: "Whole-system draw measured by the SMC\nThe battery's own output (battery card) reads ~10% higher\nGraph: last 10 minutes"
            value: Metrics.watts(isNaN(Metrics.sysPower) ? Metrics.batteryPower : Metrics.sysPower)
            detail: root.discharging ? "on battery" + (root.hasEstimate ? `  ·  ${Metrics.duration(root.battery.timeToEmpty)} left` : "") : root.charging ? `charging ${Metrics.watts(Metrics.batteryPower)}` : isNaN(Metrics.batteryPower) ? "" : "on AC"
            history: Metrics.history.power
            accent: Colors.m3error
        }
    }

    // Temperatures + fan: one row, chips sharing the width evenly (hidden
    // ones drop out of the layout).
    RowLayout {
        Layout.fillWidth: true
        spacing: Config.gap.small
        uniformCellSizes: true

        Chip {
            visible: !isNaN(Metrics.tempSoc)
            icon: "device_thermostat"
            tooltip: "Hottest SoC sensor reported by the SMC"
            text: "SoC " + Math.round(Metrics.tempSoc) + "°"
            hot: Metrics.tempSoc >= 90
        }
        Chip {
            visible: !isNaN(Metrics.tempNvme)
            icon: "hard_drive"
            tooltip: "Internal SSD temperature"
            text: "NVMe " + Math.round(Metrics.tempNvme) + "°"
            hot: Metrics.tempNvme >= 70
        }
        Chip {
            visible: !isNaN(Metrics.tempBattery)
            icon: "battery_full"
            tooltip: "Battery pack temperature"
            text: "Battery " + Math.round(Metrics.tempBattery) + "°"
            hot: Metrics.tempBattery >= 45
        }
        Chip {
            visible: !isNaN(Metrics.fan)
            icon: "mode_fan"
            tooltip: "Fastest fan"
            text: Metrics.fan > 0 ? Math.round(Metrics.fan) + " rpm" : "Fans off"
        }
    }

    // Network.
    Rectangle {
        Layout.fillWidth: true
        implicitHeight: 72
        radius: Config.radius.medium
        color: Colors.layer
        clip: true

        Tooltip {
            text: "Bytes per second across physical interfaces (loopback, containers, bridges and VPN tunnels excluded)\n↓ receive  ·  ↑ transmit\nGraph: last 10 minutes"
        }

        Sparkline {
            anchors.fill: parent
            anchors.topMargin: 28
            values: Metrics.history.netRx
            color: Colors.m3primary
        }
        Sparkline {
            anchors.fill: parent
            anchors.topMargin: 28
            values: Metrics.history.netTx
            color: Colors.m3tertiary
        }
        RowLayout {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 10
            spacing: 12

            MaterialIcon {
                text: "swap_vert"
                size: Config.icon.small
                color: Colors.m3onSurfaceVariant
            }
            StyledText {
                text: "Network"
                font.pixelSize: Config.font.small
                font.weight: Font.Medium
                color: Colors.m3onSurfaceVariant
            }
            Item {
                Layout.fillWidth: true
            }
            StyledText {
                text: "↓ " + Metrics.rate(Metrics.netRx)
                font.pixelSize: Config.font.small
                color: Colors.m3primary
            }
            StyledText {
                text: "↑ " + Metrics.rate(Metrics.netTx)
                font.pixelSize: Config.font.small
                color: Colors.m3tertiary
            }
        }
    }

    // Disk.
    Rectangle {
        Layout.fillWidth: true
        implicitHeight: diskCol.implicitHeight + 20
        radius: Config.radius.medium
        color: Colors.layer

        Tooltip {
            text: "Space used on the root filesystem (/)\nR / W: bytes per second read from and written to all physical disks"
        }

        ColumnLayout {
            id: diskCol

            anchors.fill: parent
            anchors.margins: 10
            spacing: 6

            RowLayout {
                Layout.fillWidth: true

                MaterialIcon {
                    text: "storage"
                    size: Config.icon.small
                    color: Colors.m3onSurfaceVariant
                }
                StyledText {
                    Layout.fillWidth: true
                    text: `Disk  ·  ${Metrics.bytes(Metrics.diskUsed)} of ${Metrics.bytes(Metrics.diskTotal)}`
                    font.pixelSize: Config.font.small
                    font.weight: Font.Medium
                    color: Colors.m3onSurfaceVariant
                }
                StyledText {
                    text: `R ${Metrics.rate(Metrics.diskRead)}  W ${Metrics.rate(Metrics.diskWrite)}`
                    font.pixelSize: Config.font.small
                }
            }
            Meter {
                Layout.fillWidth: true
                value: Metrics.diskUsed / Metrics.diskTotal
                fillColor: Metrics.diskUsed / Metrics.diskTotal > 0.9 ? Colors.m3error : Colors.m3primary
            }
        }
    }

    // Busiest processes: CPU from /proc, GPU from the Asahi fdinfo engine
    // time. Top 3 each; expand for up to Metrics.topN (10).
    ProcessList {
        title: "CPU by process"
        icon: "memory"
        items: Metrics.cpuTop
        fillColor: Colors.m3primary
    }
    ProcessList {
        title: "GPU by process"
        icon: "developer_board"
        items: Metrics.gpuTop
        fillColor: Colors.m3secondary
    }
    component Chip: Rectangle {
        id: chip

        property string icon
        property string text
        property string tooltip: ""
        property bool hot: false

        Layout.fillWidth: true
        implicitWidth: chipRow.implicitWidth + 20
        implicitHeight: 30
        radius: height / 2
        color: hot ? Colors.m3errorContainer : Colors.layer

        Tooltip {
            text: chip.tooltip
        }

        RowLayout {
            id: chipRow

            anchors.centerIn: parent
            spacing: 4

            MaterialIcon {
                text: chip.icon
                size: Config.icon.small
                color: chip.hot ? Colors.m3onErrorContainer : Colors.m3onSurfaceVariant
            }
            StyledText {
                text: chip.text
                font.pixelSize: Config.font.small
                color: chip.hot ? Colors.m3onErrorContainer : Colors.m3onSurface
            }
        }
    }
}
