import QtQuick
import QtQuick.Shapes
import qs

// M3 circular progress indicator with an optional icon in the middle.
Item {
    id: root

    property real value: 0 // 0..1
    property int size: 22
    property real thickness: 2.5
    property color trackColor: Colors.alpha(Colors.m3onSurface, 0.15)
    property color fillColor: Colors.m3primary
    property alias icon: glyph.text
    property alias iconColor: glyph.color
    property alias iconFill: glyph.fill

    implicitWidth: size
    implicitHeight: size

    Behavior on value {
        Anim {}
    }

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            fillColor: "transparent"
            strokeColor: root.trackColor
            strokeWidth: root.thickness
            capStyle: ShapePath.RoundCap

            PathAngleArc {
                centerX: root.size / 2
                centerY: root.size / 2
                radiusX: (root.size - root.thickness) / 2
                radiusY: radiusX
                startAngle: 0
                sweepAngle: 360
            }
        }

        ShapePath {
            fillColor: "transparent"
            strokeColor: root.fillColor
            strokeWidth: root.thickness
            capStyle: ShapePath.RoundCap

            PathAngleArc {
                centerX: root.size / 2
                centerY: root.size / 2
                radiusX: (root.size - root.thickness) / 2
                radiusY: radiusX
                startAngle: -90
                sweepAngle: 360 * Math.max(0, Math.min(1, root.value))
            }
        }
    }

    MaterialIcon {
        id: glyph

        anchors.centerIn: parent
        size: Math.round(root.size * 0.55)
        fill: 1
    }
}
