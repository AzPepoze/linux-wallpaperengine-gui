import QtQuick
import LwpeGui.Theme

NumberAnimation {
    easing.type: Easing.BezierSpline
    easing.bezierCurve: Theme.bezierCurve
}
