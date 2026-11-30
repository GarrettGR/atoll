import QtQuick
import QtQuick.Layouts
import qs
import qs.components

// One headline metric: icon + label, big value, detail line, sparkline.
Rectangle {
    id: root

    property string icon
    property string label
    property string value
    property string detail: ""
    property var history: []
    property real historyMax: NaN
    property color accent: Colors.m3primary
    property string tooltip: ""

    Layout.fillWidth: true
    implicitHeight: 118
    radius: Config.radius.medium + 4
    color: Colors.layer
    clip: true

    Tooltip {
        text: root.tooltip
    }

    Sparkline {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: 40
        values: root.history
        max: root.historyMax
        color: root.accent
    }

    ColumnLayout {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 12
        spacing: 0

        RowLayout {
            spacing: 6

            MaterialIcon {
                text: root.icon
                size: Config.icon.small
                fill: 1
                color: root.accent
            }
            StyledText {
                text: root.label
                font.pixelSize: Config.font.small
                font.weight: Font.Medium
                color: Colors.m3onSurfaceVariant
            }
        }
        StyledText {
            Layout.topMargin: 2
            text: root.value
            font.pixelSize: Config.font.headline
            font.weight: Font.Medium
        }
        StyledText {
            Layout.fillWidth: true
            visible: text !== ""
            text: root.detail
            font.pixelSize: Config.font.small
            color: Colors.m3onSurfaceVariant
        }
    }
}
