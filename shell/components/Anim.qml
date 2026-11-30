import QtQuick
import qs

// NumberAnimation with M3 standard easing.
NumberAnimation {
    duration: Config.anim.normal
    easing.type: Easing.BezierSpline
    easing.bezierCurve: Config.anim.standard
}
