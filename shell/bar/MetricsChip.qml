import QtQuick
import QtQuick.Layouts
import qs
import qs.components
import qs.services

// CPU ring + system power draw; click for the metrics panel, middle-click
// for Grafana (when configured). Hovering refreshes as often as the panel
// does. Hidden on hosts without a Prometheus URL configured. `compact` (set
// by the bar when space is short) drops the power reading; it's still in
// the tooltip.
Rectangle {
    id: root

    required property string screenName
    property bool compact: false
    readonly property bool open: UiState.panel === "metrics" && UiState.panelScreen === screenName
    readonly property bool hasPower: !isNaN(Metrics.sysPower)
    readonly property bool hasGrafana: (Config.grafanaUrl ?? "") !== ""

    // Full width and what compacting saves. Not the animated widths, so the
    // bar can decide when to compact without feeding back into it.
    readonly property real powerWidth: hasPower ? wattsReveal.fullSize : 0
    // Side padding: just the ring gets the same tight 4 px as the media
    // chip's ring; with the power reading, the roomier 8 px of a text chip.
    readonly property bool ringOnly: compact || !hasPower
    readonly property real fullWidth: ring.implicitWidth + powerWidth + (hasPower ? 16 : 8)
    // What compacting saves: the reading, and the padding down to 4 px.
    readonly property real compactSaving: fullWidth - (ring.implicitWidth + 8)

    implicitWidth: row.implicitWidth + (ringOnly ? 8 : 16)

    Behavior on implicitWidth {
        Anim {
            easing.bezierCurve: Config.anim.emphasized
        }
    }
    // As tall as the media chip's ring, so the open highlight goes around
    // the CPU ring instead of cutting through it (the bar row is shorter).
    implicitHeight: Config.icon.large
    radius: height / 2
    color: open ? Colors.m3secondaryContainer : "transparent"

    Behavior on color {
        CAnim {}
    }

    RowLayout {
        id: row

        anchors.centerIn: parent
        spacing: 0

        CircularProgress {
            id: ring

            value: isNaN(Metrics.cpu) ? 0 : Metrics.cpu
            icon: "memory"
            iconColor: Colors.m3onSurface
            fillColor: Metrics.cpu > 0.85 ? Colors.m3error : Colors.m3primary
        }
        Reveal {
            id: wattsReveal

            shown: root.hasPower && !root.compact
            leading: 6

            // Room for two digits, with tabular figures, so the chip
            // doesn't shift as the draw changes (or dips to one digit at
            // idle).
            Item {
                implicitWidth: wattsWidth.advanceWidth
                implicitHeight: watts.implicitHeight

                StyledText {
                    id: watts

                    anchors.fill: parent
                    horizontalAlignment: Text.AlignRight
                    text: Math.round(Metrics.sysPower) + " W"
                    font.features: ({
                            tnum: 1
                        })
                    color: Colors.m3onSurfaceVariant
                }
                TextMetrics {
                    id: wattsWidth

                    font: watts.font
                    text: "00 W"
                }
            }
        }
    }

    StateLayer {
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
        tooltip: root.open ? "" : `CPU ${Metrics.pct(Metrics.cpu)}` + (root.hasPower ? `  ·  system power ${Metrics.watts(Metrics.sysPower)}` : "") + "\nClick for system metrics" + (root.hasGrafana ? " · middle-click for Grafana" : "")
        onContainsMouseChanged: Metrics.watching = containsMouse
        Component.onDestruction: if (containsMouse) Metrics.watching = false
        onClicked: mouse => {
            if (mouse.button !== Qt.MiddleButton)
                UiState.togglePanel("metrics", root.screenName);
            else if (root.hasGrafana) {
                if (root.open)
                    UiState.closePanel();
                Qt.openUrlExternally(Config.grafanaUrl);
            }
        }
    }
}
