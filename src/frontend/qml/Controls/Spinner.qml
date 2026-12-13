import QtQuick
import QtQuick.Shapes
import LwpeGui.Theme

Reveal {
    id: root

    // ============================
    // Config
    // ============================
    property real spinnerSize: Theme.spinnerSize
    property real thickness: Theme.spinnerThickness
    readonly property int rotationDuration: Theme.durationSpinner
    readonly property real arcStart: -135
    readonly property real arcSweep: 90

    // ============================
    // Main logic
    // ============================
    width: root.spinnerSize
    height: root.spinnerSize

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            fillColor: "transparent"
            strokeColor: Theme.borderColor
            strokeWidth: root.thickness

            PathAngleArc {
                centerX: root.spinnerSize / 2
                centerY: root.spinnerSize / 2
                radiusX: root.spinnerSize / 2 - root.thickness / 2
                radiusY: root.spinnerSize / 2 - root.thickness / 2
                startAngle: 0
                sweepAngle: 360
            }
        }

        ShapePath {
            fillColor: "transparent"
            strokeColor: Theme.btnPrimaryBg
            strokeWidth: root.thickness

            PathAngleArc {
                centerX: root.spinnerSize / 2
                centerY: root.spinnerSize / 2
                radiusX: root.spinnerSize / 2 - root.thickness / 2
                radiusY: root.spinnerSize / 2 - root.thickness / 2
                startAngle: root.arcStart
                sweepAngle: root.arcSweep
            }
        }
    }

    RotationAnimation on rotation {
        from: 0
        to: 360
        duration: root.rotationDuration
        loops: Animation.Infinite
        running: root.visible && !Theme.performanceMode
    }
}
