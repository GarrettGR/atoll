import QtQuick
import QtQuick.Controls
import qs

// M3-style slider: thick rounded track, filled active part, icon inside the
// active track's start. Emits `moved` like Slider; scroll adjusts by 5%.
Slider {
    id: root

    property string icon: ""
    property color activeColor: Colors.m3primary
    // Icon color on the active track. (Not "onActiveColor": QML reads
    // on<Capital> names as signal handlers, which silently breaks them.)
    property color contentColor: Colors.m3onPrimary
    property int trackHeight: 36
    // Hover tooltip; "%v" is replaced with the current value as a percent.
    property string tooltip: ""

    from: 0
    to: 1
    implicitHeight: trackHeight
    padding: 0

    background: Rectangle {
        implicitHeight: root.trackHeight
        width: root.availableWidth
        height: root.trackHeight
        radius: root.trackHeight / 2
        color: Colors.layerHighest

        Rectangle {
            // Never narrower than a circle so the icon always has room.
            width: Math.max(root.trackHeight, root.visualPosition * parent.width)
            height: parent.height
            radius: parent.radius
            color: root.activeColor

            Behavior on color {
                CAnim {}
            }
        }

        MaterialIcon {
            x: (root.trackHeight - width) / 2
            anchors.verticalCenter: parent.verticalCenter
            text: root.icon
            fill: 1
            color: root.contentColor
            visible: root.icon !== ""
        }
    }

    handle: Item {}

    Tooltip {
        text: root.tooltip.replace("%v", Math.round(root.value * 100) + "%")
    }

    WheelHandler {
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: event => {
            root.value = Math.max(root.from, Math.min(root.to, root.value + (event.angleDelta.y > 0 ? 0.05 : -0.05)));
            root.moved();
        }
    }
}
