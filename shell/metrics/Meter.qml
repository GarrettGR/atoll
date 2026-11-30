import QtQuick
import QtQuick.Layouts
import qs
import qs.components

// Thin horizontal usage bar (0..1).
Rectangle {
    id: meter

    property real value: 0
    // Animate changes, but not the initial fill when a row first appears.
    property bool settled: false

    Component.onCompleted: Qt.callLater(() => settled = true)

    property color fillColor: Colors.m3primary

    implicitHeight: 6
    radius: 3
    color: Colors.layerHighest

    Rectangle {
        width: parent.width * Math.max(0, Math.min(1, isNaN(parent.value) ? 0 : parent.value))
        height: parent.height
        radius: parent.radius
        color: parent.fillColor

        Behavior on width {
            enabled: meter.settled

            Anim {}
        }
    }
}
