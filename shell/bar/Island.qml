import QtQuick
import QtQuick.Layouts
import qs
import qs.components

// A pill-shaped tonal surface that sizes to its children (laid out in a
// RowLayout, so children can use Layout.* properties).
Rectangle {
    id: root

    default property alias content: row.data
    property alias spacing: row.spacing
    property real maxWidth: Infinity

    readonly property int pad: Math.round(height * 0.18)
    // Vertical padding; defaults to `pad`. An island whose content is
    // taller than that leaves room for lowers it (see the right island).
    property int vpad: pad

    implicitWidth: Math.min(maxWidth, row.implicitWidth + pad * 2)
    // Islands size to content unless given an explicit width.
    width: implicitWidth
    height: parent ? parent.height - Config.gap.inset * 2 : 0
    y: Config.gap.inset
    radius: height / 2
    color: Colors.alpha(Colors.m3surfaceContainer, Config.barOpacity)

    Behavior on color {
        CAnim {}
    }
    // No width animation here: animating the container while its content
    // has already changed squeezes the row every frame (the "jiggle"). Items
    // animate their own size instead (components/Reveal.qml) and the island
    // just follows.

    RowLayout {
        id: row

        anchors.fill: parent
        anchors.leftMargin: root.pad
        anchors.rightMargin: root.pad
        anchors.topMargin: root.vpad
        anchors.bottomMargin: root.vpad
        spacing: Config.gap.medium
    }
}
