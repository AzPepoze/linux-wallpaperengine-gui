import QtQuick
import QtQuick.Templates as T
import LwpeGui.Theme

T.Switch {
    id: root

    // ============================
    // Config
    // ============================
    readonly property int trackWidth: 44
    readonly property int trackHeight: 24
    readonly property int thumbSize: 18
    readonly property int thumbInset: 3
    readonly property real hoverLift: 0.1
    readonly property int focusRingWidth: 3
    readonly property color thumbColor: Theme.colorWhite

    // ============================
    // Helpers
    // ============================
    function trackColor() {
        const base = root.checked ? Theme.rangeFill : Theme.rangeTrack
        return root.hovered ? Theme.mix(base, Theme.colorWhite, root.hoverLift) : base
    }

    // ============================
    // Main logic
    // ============================
    implicitWidth: root.trackWidth
    implicitHeight: root.trackHeight
    padding: 0
    spacing: 0

    indicator: Rectangle {
        width: root.trackWidth
        height: root.trackHeight
        radius: Theme.radiusFull
        color: root.trackColor()

        Behavior on color {
            ColorAnimation {
                duration: Theme.duration(250)
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Theme.bezierCurve
            }
        }

        Rectangle {
            width: root.thumbSize
            height: root.thumbSize
            radius: Theme.radiusFull
            color: root.thumbColor
            x: root.checked ? root.trackWidth - root.thumbSize - root.thumbInset : root.thumbInset
            y: root.thumbInset

            Behavior on x {
                NumberAnimation {
                    duration: Theme.duration(250)
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: Theme.springCurve
                }
            }
        }

        Rectangle {
            anchors.fill: parent
            anchors.margins: -root.focusRingWidth
            radius: Theme.radiusFull
            color: "transparent"
            border.width: root.focusRingWidth
            border.color: Theme.focusRing
            opacity: root.visualFocus ? 1 : 0
            visible: opacity > 0

            Behavior on opacity {
                EasedAnimation { duration: Theme.durationBase }
            }
        }
    }

    HoverHandler {
        cursorShape: Qt.PointingHandCursor
    }
}
