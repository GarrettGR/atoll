import QtQuick
import qs

// Round icon button. `toggled` switches to the filled/primary style.
Rectangle {
    id: root

    property alias icon: glyph.text
    property int size: 36
    property bool toggled: false
    property color baseColor: "transparent"
    property color toggledColor: Colors.m3primary
    property color iconColor: Colors.m3onSurfaceVariant
    property color toggledIconColor: Colors.m3onPrimary
    property alias iconSize: glyph.size
    property alias tooltip: layer.tooltip

    signal clicked

    implicitWidth: size
    implicitHeight: size
    radius: size / 2
    color: toggled ? toggledColor : baseColor

    Behavior on color {
        CAnim {}
    }

    MaterialIcon {
        id: glyph

        anchors.centerIn: parent
        fill: root.toggled ? 1 : 0
        color: root.toggled ? root.toggledIconColor : root.iconColor
    }

    StateLayer {
        id: layer

        // Tint with the icon's own color: Colors.m3onSurface was invisible
        // on light surfaces (e.g. the chevron on an active Wi-Fi tile).
        color: root.toggled ? root.toggledIconColor : root.iconColor
        onClicked: root.clicked()
    }
}
