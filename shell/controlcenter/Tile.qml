import QtQuick
import QtQuick.Layouts
import qs
import qs.components

// M3 quick-settings tile. The left part toggles; if `expandable`, a chevron
// on the right opens a detail list (Wi-Fi networks, Bluetooth devices), or
// with `actionIcon` set, that icon does something else (e.g. settings).
Rectangle {
    id: root

    property string icon
    property string label
    property string sublabel: ""
    property bool active: false
    property bool expandable: false
    property bool expanded: false
    property string tooltip: ""
    property string expandTooltip: expanded ? "Hide details" : "Show details"
    property string actionIcon: ""

    signal toggled
    signal expandToggled

    Layout.fillWidth: true
    implicitHeight: 60
    radius: Config.radius.medium + 4
    color: active ? Colors.m3primary : Colors.layerHigh

    Behavior on color {
        CAnim {}
    }

    StateLayer {
        color: root.active ? Colors.m3onPrimary : Colors.m3onSurface
        tooltip: root.tooltip
        onClicked: root.toggled()
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 14
        anchors.rightMargin: 6
        spacing: Config.gap.medium

        MaterialIcon {
            text: root.icon
            size: Config.icon.large
            fill: root.active ? 1 : 0
            color: root.active ? Colors.m3onPrimary : Colors.m3onSurfaceVariant
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0

            StyledText {
                Layout.fillWidth: true
                text: root.label
                font.weight: Font.Medium
                color: root.active ? Colors.m3onPrimary : Colors.m3onSurface
            }
            StyledText {
                Layout.fillWidth: true
                visible: text !== ""
                text: root.sublabel
                font.pixelSize: Config.font.small
                color: root.active ? Colors.alpha(Colors.m3onPrimary, 0.8) : Colors.m3onSurfaceVariant
            }
        }

        IconButton {
            visible: root.expandable
            size: 32
            icon: root.actionIcon || (root.expanded ? "expand_less" : "expand_more")
            iconColor: root.active ? Colors.m3onPrimary : Colors.m3onSurfaceVariant
            tooltip: root.expandTooltip
            onClicked: root.expandToggled()
        }
    }
}
