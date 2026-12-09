import QtQuick
import Wpe.Theme

Item {
    id: root

    // ============================
    // Config
    // ============================
    property real radius: Theme.radiusMd
    property color fillColor: Theme.previewPlaceholderBg

    // ============================
    // State
    // ============================
    readonly property bool animating: root.visible && !Theme.performanceMode

    // ============================
    // Main logic
    // ============================
    Rectangle {
        anchors.fill: parent
        radius: root.radius
        color: root.fillColor
        clip: true

        Rectangle {
            id: shimmer

            width: parent.width
            height: parent.height
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: "transparent" }
                GradientStop { position: 0.5; color: Theme.tintStrong }
                GradientStop { position: 1.0; color: "transparent" }
            }

            NumberAnimation on x {
                from: -shimmer.width
                to: shimmer.parent.width
                duration: Theme.durationShimmer
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Theme.bezierCurve
                loops: Animation.Infinite
                running: root.animating
            }
        }
    }
}
