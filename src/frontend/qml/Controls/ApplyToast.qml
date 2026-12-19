import QtQuick
import LwpeGui.Theme

Item {
    id: root

    // ============================
    // Config
    // ============================
    readonly property int pillHeight: 44
    readonly property int collapsedWidth: 44
    readonly property int maxWidth: 560
    readonly property int bottomOffset: 28
    readonly property int expandDelayMs: 60
    readonly property int collapseAtMs: 2000
    readonly property int hideAtMs: 2400
    readonly property int slideOffset: 16
    readonly property int showDuration: 300
    readonly property int hideDuration: 250
    readonly property int widthDuration: 450
    readonly property int iconSize: 20
    readonly property int paddingX: 12
    readonly property int labelGap: 10
    readonly property int borderWidth: 1
    readonly property int labelSize: Theme.fontSizeBase
    readonly property string successIcon: "check_circle"
    readonly property string errorIcon: "error"

    // ============================
    // State
    // ============================
    property string message: ""
    property string type: "success"
    property bool shown: false
    property bool expanded: false
    readonly property int expandedWidth: Math.min(root.maxWidth, Math.ceil(root.paddingX * 2 + root.iconSize + root.labelGap + labelText.implicitWidth))

    // ============================
    // Helpers
    // ============================
    function typeColor() {
        return root.type === "error" ? Theme.errorBg : Theme.successBg
    }

    function show(text, kind) {
        root.message = text
        root.type = kind
        root.shown = true
        root.expanded = false
        expandTimer.restart()
        collapseTimer.restart()
        hideTimer.restart()
    }

    // ============================
    // Main logic
    // ============================
    anchors.bottom: parent ? parent.bottom : undefined
    anchors.bottomMargin: root.bottomOffset
    anchors.horizontalCenter: parent ? parent.horizontalCenter : undefined
    width: pill.width
    height: pill.height
    enabled: false

    Connections {
        target: ApplyToastManager

        function onShowRequested(text, kind) {
            root.show(text, kind)
        }
    }

    Timer {
        id: expandTimer

        interval: root.expandDelayMs
        onTriggered: root.expanded = true
    }

    Timer {
        id: collapseTimer

        interval: root.collapseAtMs
        onTriggered: root.expanded = false
    }

    Timer {
        id: hideTimer

        interval: root.hideAtMs
        onTriggered: root.shown = false
    }

    Rectangle {
        id: pill

        width: root.expanded ? root.expandedWidth : root.collapsedWidth
        height: root.pillHeight
        radius: Theme.radiusFull
        color: Theme.bgOverlay
        border.width: root.borderWidth
        border.color: Theme.borderColor
        clip: true
        opacity: 0
        visible: opacity > 0

        states: State {
            name: "shown"
            when: root.shown

            PropertyChanges {
                target: pill
                opacity: 1
            }
        }

        transitions: [
            Transition {
                to: "shown"

                PropertyAction {
                    property: "y"
                    value: root.slideOffset
                }
                ParallelAnimation {
                    NumberAnimation {
                        property: "opacity"
                        to: 1
                        duration: Theme.duration(root.showDuration)
                        easing.type: Easing.OutCubic
                    }
                    NumberAnimation {
                        property: "y"
                        to: 0
                        duration: Theme.duration(root.showDuration)
                        easing.type: Easing.OutCubic
                    }
                }
            },
            Transition {
                from: "shown"

                NumberAnimation {
                    property: "opacity"
                    to: 0
                    duration: Theme.duration(root.hideDuration)
                    easing.type: Easing.Linear
                }
            }
        ]

        Behavior on width {
            NumberAnimation {
                duration: Theme.duration(root.widthDuration)
                easing.type: Easing.BezierSpline
                easing.bezierCurve: [0.2, 0.8, 0.2, 1, 1, 1]
            }
        }

        Icon {
            id: statusIcon

            x: root.paddingX + (root.collapsedWidth - root.paddingX * 2 - width) / 2
            anchors.verticalCenter: parent.verticalCenter
            name: root.type === "error" ? root.errorIcon : root.successIcon
            size: root.iconSize
            color: root.typeColor()
        }

        Text {
            id: labelText

            x: statusIcon.x + statusIcon.width + root.labelGap
            width: pill.width - x - root.paddingX
            anchors.verticalCenter: parent.verticalCenter
            text: root.message
            elide: Text.ElideRight
            color: Theme.textColor
            font.family: Theme.fontFamily
            font.pixelSize: root.labelSize
            font.weight: Font.Medium
            opacity: root.expanded ? 1 : 0

            Behavior on opacity {
                EasedAnimation {
                    duration: Theme.duration(root.widthDuration)
                }
            }
        }
    }
}
