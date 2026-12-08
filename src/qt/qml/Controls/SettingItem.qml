pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import Wpe.Theme

Rectangle {
    id: root

    // ============================
    // Config
    // ============================
    property string label: ""
    property string description: ""
    property bool vertical: false
    property bool alignEnd: true
    readonly property int wideBreakpoint: 900
    readonly property int padding: 20
    readonly property int gap: 32
    readonly property int verticalGap: 16
    readonly property int controlGap: 12
    readonly property int labelSize: 17
    readonly property int descriptionSize: 14
    readonly property real labelSpacing: -0.2
    readonly property int textGap: 6
    readonly property real hoverBrightness: 1.2
    readonly property int borderWidth: 1
    readonly property var hoverCurve: [0, 0, 0.58, 1, 1, 1]
    readonly property int restShadowBlur: 8
    readonly property int hoverShadowBlur: 12
    readonly property int restShadowOffset: 2
    readonly property int hoverShadowOffset: 4
    readonly property color restShadowColor: Qt.rgba(0, 0, 0, 0.1)
    readonly property color hoverShadowColor: Qt.rgba(0, 0, 0, 0.2)

    // ============================
    // Helpers
    // ============================
    function fillColor() {
        return root.hovered ? Qt.lighter(Theme.bgSurface, root.hoverBrightness) : Theme.bgSurface
    }

    // ============================
    // Main logic
    // ============================
    property alias controls: controlFlow.data
    readonly property bool wide: Window.width >= root.wideBreakpoint && !root.vertical

    readonly property bool hovered: hoverHandler.hovered

    implicitWidth: 400
    implicitHeight: layoutFlow.implicitHeight + root.padding * 2
    radius: Theme.radiusXl
    color: root.fillColor()
    border.width: root.borderWidth
    border.color: root.hovered ? Theme.borderColorHover : Theme.borderColor
    layer.enabled: true
    layer.effect: MultiEffect {
        shadowEnabled: true
        shadowBlur: 1
        shadowOpacity: 1
        shadowHorizontalOffset: 0
        shadowColor: root.hovered ? root.hoverShadowColor : root.restShadowColor
        blurMax: root.hovered ? root.hoverShadowBlur : root.restShadowBlur
        shadowVerticalOffset: root.hovered ? root.hoverShadowOffset : root.restShadowOffset

        Behavior on shadowColor {
            ColorAnimation {
                duration: Theme.durationBase
                easing.type: Easing.BezierSpline
                easing.bezierCurve: root.hoverCurve
            }
        }

        Behavior on blurMax {
            NumberAnimation {
                duration: Theme.durationBase
                easing.type: Easing.BezierSpline
                easing.bezierCurve: root.hoverCurve
            }
        }

        Behavior on shadowVerticalOffset {
            NumberAnimation {
                duration: Theme.durationBase
                easing.type: Easing.BezierSpline
                easing.bezierCurve: root.hoverCurve
            }
        }
    }

    Behavior on color {
        ColorAnimation {
            duration: Theme.durationBase
            easing.type: Easing.BezierSpline
            easing.bezierCurve: root.hoverCurve
        }
    }

    Behavior on border.color {
        ColorAnimation {
            duration: Theme.durationBase
            easing.type: Easing.BezierSpline
            easing.bezierCurve: root.hoverCurve
        }
    }

    HoverHandler {
        id: hoverHandler
    }

    Flow {
        id: layoutFlow

        x: root.padding
        y: root.padding
        width: root.width - root.padding * 2
        spacing: root.wide ? 0 : root.verticalGap

        Column {
            id: info

            width: root.wide && root.alignEnd ? layoutFlow.width - controlFlow.width - root.gap : layoutFlow.width
            spacing: root.textGap

            Text {
                visible: root.label !== ""
                text: root.label
                color: Theme.textColor
                font.family: Theme.fontFamily
                font.pixelSize: root.labelSize
                font.weight: Font.Bold
                font.letterSpacing: root.labelSpacing
                wrapMode: Text.WordWrap
                width: parent.width
            }

            Text {
                visible: root.description !== ""
                text: root.description
                color: Theme.textMuted
                font.family: Theme.fontFamily
                font.pixelSize: root.descriptionSize
                wrapMode: Text.WordWrap
                lineHeight: 1.5
                lineHeightMode: Text.ProportionalHeight
                width: parent.width
            }
        }

        Flow {
            id: controlFlow

            flow: root.vertical ? Flow.TopToBottom : Flow.LeftToRight
            spacing: root.vertical ? root.controlGap : root.textGap * 2
            width: root.vertical ? layoutFlow.width : implicitWidth
        }
    }
}
