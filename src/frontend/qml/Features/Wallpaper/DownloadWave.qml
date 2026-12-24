pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Shapes
import LwpeGui.Controls
import LwpeGui.Theme

// The water that rises with a download: two waves moving in opposite directions.
Item {
    id: root

    // ============================
    // Config
    // ============================
    readonly property int waveHeight: 10
    readonly property int frontDrop: 6
    readonly property real backOpacity: 0.5
    readonly property int frontDuration: 3000
    readonly property int backDuration: 4500
    readonly property int levelDuration: 400
    // One cubic curve with these control points looks like one sine wave.
    readonly property real sineControlX: 0.3642
    readonly property real sineControlY: root.waveHeight * 1.732

    // ============================
    // Inputs
    // ============================
    property real percent: 0
    property color color: Theme.downloadProgress

    // ============================
    // State
    // ============================
    property real level: root.height * root.percent / 100

    Behavior on level {
        EasedAnimation {
            duration: Theme.duration(root.levelDuration)
        }
    }

    // ============================
    // Main logic
    // ============================
    clip: true
    layer.enabled: true
    layer.samples: 4

    // Two equal waves side by side, so moving by one width repeats without a jump.
    component Wave: Shape {
        id: wave

        property bool reversed: false
        property int durationMs: 0
        readonly property real period: root.width
        readonly property real middle: root.waveHeight / 2
        readonly property real depth: root.height + root.waveHeight

        width: wave.period * 2
        height: wave.depth

        NumberAnimation on x {
            running: wave.durationMs > 0
            from: wave.reversed ? -wave.period : 0
            to: wave.reversed ? 0 : -wave.period
            duration: wave.durationMs
            loops: Animation.Infinite
        }

        ShapePath {
            fillColor: root.color
            strokeColor: "transparent"
            startX: 0
            startY: wave.middle

            PathCubic {
                x: wave.period
                y: wave.middle
                control1X: wave.period * root.sineControlX
                control1Y: wave.middle - root.sineControlY
                control2X: wave.period * (1 - root.sineControlX)
                control2Y: wave.middle + root.sineControlY
            }
            PathCubic {
                x: wave.period * 2
                y: wave.middle
                control1X: wave.period * (1 + root.sineControlX)
                control1Y: wave.middle - root.sineControlY
                control2X: wave.period * (2 - root.sineControlX)
                control2Y: wave.middle + root.sineControlY
            }
            PathLine { x: wave.period * 2; y: wave.depth }
            PathLine { x: 0; y: wave.depth }
        }
    }

    Wave {
        y: root.height - root.level
        reversed: true
        durationMs: Theme.duration(root.backDuration)
        opacity: root.backOpacity
    }

    Wave {
        y: root.height - root.level + root.frontDrop
        durationMs: Theme.duration(root.frontDuration)
    }
}
