import QtQuick
import LwpeGui.Theme
import LwpeGui.Controls

Rectangle {
    id: root

    // ============================
    // Config
    // ============================

    property string icon: ""
    property string label: ""
    property bool active: false
    readonly property int iconSize: 18
    readonly property int paddingY: 12
    readonly property int paddingX: 20
    readonly property int hoverShift: 4
    readonly property int gap: 14
    readonly property int fontSize: 15
    readonly property real activeFillAlpha: 0.18
    readonly property real activeBorderAlpha: 0.5
    readonly property color accent: Theme.btnPrimaryHoverBg
    readonly property color activeFill: Qt.rgba(root.accent.r, root.accent.g, root.accent.b, root.activeFillAlpha)
    readonly property color activeBorder: Qt.rgba(root.accent.r, root.accent.g, root.accent.b, root.activeBorderAlpha)
    readonly property color hoverFill: hover.hovered ? Theme.bgSurfaceHover : "transparent"
    readonly property color contentColor: root.active || hover.hovered ? Theme.textColor : Theme.textMuted

    // ============================
    // Helpers
    // ============================

    signal clicked()

    // ============================
    // Main logic
    // ============================

    width: parent ? parent.width : 0
    height: Math.max(root.iconSize, labelText.implicitHeight) + root.paddingY * 2
    radius: Theme.radiusLg
    color: root.active ? root.activeFill : root.hoverFill
    border.width: root.active || activeFocus ? 1 : 0
    border.color: root.active ? root.activeBorder : Theme.borderColorHover

    Behavior on border.color {
        EasedColorAnimation { duration: Theme.durationBase }
    }
    activeFocusOnTab: true

    Behavior on color {
        ColorAnimation {
            duration: Theme.durationBase
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Theme.bezierCurve
        }
    }

    Keys.onReturnPressed: root.clicked()
    Keys.onEnterPressed: root.clicked()
    Keys.onSpacePressed: root.clicked()

    HoverHandler {
        id: hover
    }

    TapHandler {
        onTapped: root.clicked()
    }

    Row {
        x: root.paddingX + (hover.hovered ? root.hoverShift : 0)
        anchors.verticalCenter: parent.verticalCenter
        spacing: root.gap

        Behavior on x {
            NumberAnimation {
                duration: Theme.durationBase
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Theme.bezierCurve
            }
        }

        Icon {
            name: root.icon
            size: root.iconSize
            color: root.active ? root.accent : root.contentColor
            anchors.verticalCenter: parent.verticalCenter

            Behavior on color {
                ColorAnimation {
                    duration: Theme.durationBase
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: Theme.bezierCurve
                }
            }
        }

        Text {
            id: labelText

            text: root.label
            color: root.contentColor
            font.family: Theme.fontFamily
            font.pixelSize: root.fontSize
            font.weight: Font.DemiBold
            anchors.verticalCenter: parent.verticalCenter

            Behavior on color {
                ColorAnimation {
                    duration: Theme.durationBase
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: Theme.bezierCurve
                }
            }
        }
    }
}
