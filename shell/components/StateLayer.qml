import QtQuick
import qs

// M3 state layer: a tinted overlay that shows hover and press, plus the
// MouseArea that drives it. Put it inside any rounded surface and handle
// `clicked` / `wheel` here. `color` should be the surface's *content* color
// (icon/text), so the tint is visible on light and dark surfaces alike.
// `tooltip` shows a hover tooltip.
MouseArea {
    id: root

    property color color: Colors.m3onSurface
    property real radius: parent?.radius ?? 0
    property bool disabled: false
    property alias tooltip: tip.text

    anchors.fill: parent
    hoverEnabled: true
    cursorShape: disabled ? Qt.ArrowCursor : Qt.PointingHandCursor
    enabled: !disabled
    onPressedChanged: if (pressed) tip.hide()

    Tooltip {
        id: tip
    }

    Rectangle {
        anchors.fill: parent
        radius: root.radius
        color: root.color
        opacity: root.pressed ? Colors.pressOpacity : root.containsMouse ? Colors.hoverOpacity : 0

        Behavior on opacity {
            Anim {
                duration: Config.anim.fast
            }
        }
    }
}
