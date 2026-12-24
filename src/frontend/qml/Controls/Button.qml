import QtQuick
import QtQuick.Templates as T
import LwpeGui.Theme

T.Button {
    id: root

    // ============================
    // Config
    // ============================
    property string variant: "primary"
    property int radius: Theme.radiusSm
    readonly property real labelSize: 14
    readonly property int paddingX: 16
    readonly property int paddingY: 8
    readonly property int contentGap: 8
    readonly property int ghostBorderWidth: 1
    readonly property real pressedScale: 0.95
    readonly property real disabledOpacity: 0.5
    property color labelColor: labelFor(root.variant, root.hovered)

    // ============================
    // Helpers
    // ============================
    function backgroundFor(name, hovered) {
        switch (name) {
        case "secondary":
            return hovered ? Theme.btnSecondaryHoverBg : Theme.btnSecondaryBg
        case "ghost":
            return hovered ? Theme.bgSurface : "transparent"
        case "danger":
            return hovered ? Theme.errorBg : Theme.errorBgTranslucent
        default:
            return hovered ? Theme.btnPrimaryHoverBg : Theme.btnPrimaryBg
        }
    }

    function labelFor(name, hovered) {
        return name === "danger" && !hovered ? Theme.errorColor : Theme.btnPrimaryText
    }

    // ============================
    // Main logic
    // ============================
    default property alias content: row.data

    leftPadding: root.paddingX
    rightPadding: root.paddingX
    topPadding: root.paddingY
    bottomPadding: root.paddingY
    font.family: Theme.fontFamily
    font.pixelSize: root.labelSize
    font.weight: Font.DemiBold
    implicitWidth: Math.max(implicitBackgroundWidth, implicitContentWidth + leftPadding + rightPadding)
    implicitHeight: Math.max(implicitBackgroundHeight, implicitContentHeight + topPadding + bottomPadding)
    opacity: root.enabled ? 1 : root.disabledOpacity
    scale: root.pressed && root.enabled ? root.pressedScale : 1

    Behavior on labelColor { EasedColorAnimation { duration: Theme.durationBase } }
    Behavior on opacity {
        EasedAnimation { duration: Theme.durationBase }
    }
    Behavior on scale {
        NumberAnimation {
            duration: Theme.durationBase
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Theme.bezierCurve
        }
    }

    contentItem: Row {
        id: row

        spacing: root.contentGap
        width: row.implicitWidth
        height: row.implicitHeight

        Text {
            visible: root.text !== ""
            text: root.text
            color: root.labelColor
            font: root.font
        }
    }

    background: Rectangle {
        radius: root.radius
        color: root.backgroundFor(root.variant, root.hovered)
        border.width: root.variant === "ghost" ? root.ghostBorderWidth : 0
        border.color: root.hovered ? Theme.borderColorHover : Theme.borderColor

        Behavior on border.color {
            EasedColorAnimation { duration: Theme.durationBase }
        }

        Behavior on color {
            ColorAnimation {
                duration: Theme.durationBase
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Theme.bezierCurve
            }
        }
    }

    HoverHandler {
        cursorShape: root.enabled ? Qt.PointingHandCursor : Qt.ForbiddenCursor
    }
}
