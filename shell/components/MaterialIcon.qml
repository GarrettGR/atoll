import QtQuick
import qs

// Material Symbols glyph by ligature name ("wifi", "volume_up", ...).
// `fill` animates the variable FILL axis (outlined ↔ filled).
Text {
    id: root

    property real fill: 0
    property int size: Config.icon.body

    font.family: Config.fontIcon
    font.pixelSize: size
    font.variableAxes: ({
            FILL: root.fill,
            opsz: Math.max(20, Math.min(48, root.size)),
            wght: 500
        })
    color: Colors.m3onSurface
    horizontalAlignment: Text.AlignHCenter
    verticalAlignment: Text.AlignVCenter
    renderType: Text.NativeRendering

    Behavior on fill {
        Anim {}
    }
    Behavior on color {
        CAnim {}
    }
}
