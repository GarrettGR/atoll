pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs
import qs.components
import qs.services

// Busiest processes for one resource: top 3, expandable to Metrics.topN.
Rectangle {
    id: list

    property string title
    property string icon
    property var items: []
    property color fillColor: Colors.m3primary
    property bool expanded: false

    Layout.fillWidth: true
    visible: items.length > 0
    implicitHeight: listCol.implicitHeight + 20
    radius: Config.radius.medium
    color: Colors.layer

    Behavior on implicitHeight {
        Anim {
            easing.bezierCurve: Config.anim.emphasized
        }
    }

    ColumnLayout {
        id: listCol

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 10
        spacing: 6

        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            MaterialIcon {
                text: list.icon
                size: Config.icon.small
                color: Colors.m3onSurfaceVariant
            }
            StyledText {
                Layout.fillWidth: true
                text: list.title
                font.pixelSize: Config.font.small
                font.weight: Font.Medium
                color: Colors.m3onSurfaceVariant
            }
            // Show more / less.
            Rectangle {
                visible: list.items.length > 3
                implicitWidth: moreRow.implicitWidth + 16
                implicitHeight: 24
                radius: height / 2
                color: Colors.layerHigh

                RowLayout {
                    id: moreRow

                    anchors.centerIn: parent
                    spacing: 2

                    StyledText {
                        text: list.expanded ? "Top 3" : "Top " + list.items.length
                        font.pixelSize: Config.font.small
                        color: Colors.m3onSurfaceVariant
                    }
                    MaterialIcon {
                        text: list.expanded ? "expand_less" : "expand_more"
                        size: Config.icon.small
                        color: Colors.m3onSurfaceVariant
                    }
                }
                StateLayer {
                    readonly property int shown: Math.min(list.items.length, list.expanded ? Metrics.topN : 3)
                    readonly property int other: Math.min(list.items.length, list.expanded ? 3 : Metrics.topN)

                    tooltip: `Showing: top ${shown}\nClick for: top ${other}`
                    onClicked: list.expanded = !list.expanded
                }
            }
        }
        // Indexed by position, not by the array itself: each refresh
        // produces a new array, and a model change recreates every row
        // (re-animating its bar from zero). Rows now persist and only their
        // values change.
        Repeater {
            model: Math.min(list.items.length, list.expanded ? Metrics.topN : 3)

            delegate: RowLayout {
                id: entry

                required property int index
                readonly property var modelData: list.items[index] ?? ({
                        process: "",
                        util: 0
                    })

                Layout.fillWidth: true
                spacing: 10

                StyledText {
                    Layout.preferredWidth: 130
                    text: entry.modelData.process

                    Tooltip {
                        text: entry.modelData.process + "\n" + Metrics.pct(entry.modelData.util) + (list.title.startsWith("CPU") ? " of all cores, including its short-lived child processes" : " of GPU time")
                    }
                    font.pixelSize: Config.font.small
                }
                Meter {
                    Layout.fillWidth: true
                    value: entry.modelData.util
                    fillColor: list.fillColor
                }
                StyledText {
                    Layout.preferredWidth: 44
                    horizontalAlignment: Text.AlignRight
                    text: Metrics.pct(entry.modelData.util)
                    font.pixelSize: Config.font.small
                    font.features: ({
                            tnum: 1
                        })
                }
            }
        }
    }
}
