import QtQuick
import LwpeGui.Controls
import LwpeGui.Theme

Rectangle {
    id: root

    // ============================
    // Config
    // ============================
    readonly property int paddingX: 10
    readonly property int paddingY: 7
    readonly property int gap: 10
    readonly property int checkboxSize: 20
    readonly property int checkboxBorderWidth: 2
    readonly property int checkboxRadius: 4
    readonly property int checkIconSize: 14
    readonly property int labelSize: 14
    readonly property real hoverScale: 1.02
    readonly property real hoverTintAlpha: 0.05
    readonly property real activeTintAlpha: 0.15

    // ============================
    // Inputs
    // ============================
    property string label: ""
    property bool active: false

    signal clicked()

    // ============================
    // Helpers
    // ============================
    function tintFor() {
        if (root.active)
            return Qt.alpha(Theme.primaryRawRgb, root.activeTintAlpha)
        if (hover.hovered)
            return Qt.alpha(Theme.primaryRawRgb, root.hoverTintAlpha)
        return "transparent"
    }

    function labelColor() {
        return root.active || hover.hovered ? Theme.textColor : Theme.textMuted
    }

    function checkboxFill() {
        if (root.active)
            return Theme.btnPrimaryBg
        return hover.hovered ? Theme.bgSurfaceActive : "transparent"
    }

    function checkboxBorder() {
        return root.active || hover.hovered ? Theme.btnPrimaryBg : Theme.borderColor
    }

    // ============================
    // Main logic
    // ============================
    implicitHeight: row.implicitHeight + root.paddingY * 2
    height: root.implicitHeight
    radius: Theme.radiusMd
    color: root.tintFor()

    Behavior on color {
        EasedColorAnimation { duration: Theme.durationBase }
    }

    border.width: 1
    border.color: root.active ? Theme.btnPrimaryBg : "transparent"

    Behavior on border.color {
        EasedColorAnimation { duration: Theme.durationBase }
    }
    clip: true
    scale: hover.hovered ? root.hoverScale : 1

    Behavior on scale {
        NumberAnimation {
            duration: Theme.durationBase
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Theme.bezierCurve
        }
    }

    Row {
        id: row

        x: root.paddingX
        anchors.verticalCenter: parent.verticalCenter
        width: root.width - root.paddingX * 2
        spacing: root.gap

        Rectangle {
            id: checkbox

            width: root.checkboxSize
            height: root.checkboxSize
            anchors.verticalCenter: parent.verticalCenter
            radius: root.checkboxRadius
            color: root.checkboxFill()

            Behavior on color {
                EasedColorAnimation { duration: Theme.durationBase }
            }

            border.width: root.checkboxBorderWidth
            border.color: root.checkboxBorder()

            Behavior on border.color {
                EasedColorAnimation { duration: Theme.durationBase }
            }

            Icon {
                anchors.centerIn: parent
                opacity: root.active ? 1 : 0
                visible: opacity > 0
                name: "check"
                size: root.checkIconSize
                color: Theme.colorWhite

                Behavior on opacity {
                    EasedAnimation { duration: Theme.durationBase }
                }
            }
        }

        Text {
            width: row.width - checkbox.width - root.gap
            anchors.verticalCenter: parent.verticalCenter
            text: root.label
            color: root.labelColor()

            Behavior on color {
                EasedColorAnimation { duration: Theme.durationBase }
            }
            elide: Text.ElideRight
            font.family: Theme.fontFamily
            font.pixelSize: root.labelSize
            font.weight: Font.Medium
        }
    }

    HoverHandler {
        id: hover

        cursorShape: Qt.PointingHandCursor
    }

    TapHandler {
        onTapped: root.clicked()
    }
}
