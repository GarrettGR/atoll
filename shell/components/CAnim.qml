import QtQuick
import qs

// ColorAnimation with M3 standard easing; also smooths wallpaper recolors.
ColorAnimation {
    duration: Config.anim.normal
    easing.type: Easing.BezierSpline
    easing.bezierCurve: Config.anim.standard
}
