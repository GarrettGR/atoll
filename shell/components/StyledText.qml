import QtQuick
import qs

Text {
    color: Colors.m3onSurface
    font.family: Config.fontSans
    font.pixelSize: Config.font.body
    verticalAlignment: Text.AlignVCenter
    elide: Text.ElideRight
    renderType: Text.NativeRendering

    Behavior on color {
        CAnim {}
    }
}
