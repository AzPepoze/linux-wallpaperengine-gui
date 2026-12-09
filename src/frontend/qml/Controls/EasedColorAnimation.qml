import QtQuick
import Wpe.Theme

ColorAnimation {
    easing.type: Easing.BezierSpline
    easing.bezierCurve: Theme.bezierCurve
}
