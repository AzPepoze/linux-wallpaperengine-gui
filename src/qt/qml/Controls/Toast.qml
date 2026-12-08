import QtQuick
import Wpe.Theme

Rectangle {
    id: root

    // ============================
    // Config
    // ============================
    property int toastId: 0
    property string message: ""
    property string type: "success"
    property int duration: 3000
    property int remaining: duration
    property bool paused: false
    readonly property int minWidth: 280
    readonly property int maxWidth: 420
    readonly property int paddingLeft: 12
    readonly property int paddingRight: 10
    readonly property int paddingTop: 12
    readonly property int paddingBottom: 14
    readonly property int gap: 12
    readonly property int iconChip: 28
    readonly property int iconSize: 18
    readonly property int closeSize: 16
    readonly property int closePadding: 4
    readonly property int closeRadius: 4
    readonly property int countdownHeight: 2
    readonly property int borderWidth: 1
    readonly property int enterOffset: 24
    readonly property int enterDuration: 300
    readonly property real chipTintAlpha: 0.15
    readonly property real textSize: 13
    readonly property real lineHeight: 1.4

    // ============================
    // Helpers
    // ============================
    function typeColor() {
        switch (root.type) {
        case "error": return Theme.errorBg
        case "warn": return Theme.warnBg
        case "info": return Theme.infoBg
        default: return Theme.successBg
        }
    }

    function typeIcon() {
        switch (root.type) {
        case "error": return "error"
        case "warn": return "warning"
        case "info": return "info"
        default: return "check_circle"
        }
    }

    // ============================
    // Main logic
    // ============================
    implicitWidth: Math.max(root.minWidth, Math.min(root.maxWidth, contentRow.implicitWidth + root.paddingLeft + root.paddingRight))
    implicitHeight: Math.max(contentRow.implicitHeight, root.iconChip) + root.paddingTop + root.paddingBottom
    radius: Theme.radiusLg
    color: Theme.bgOverlay
    border.width: root.borderWidth
    border.color: hoverHandler.hovered ? Theme.borderColorHover : Theme.borderColor
    clip: true
    opacity: 1

    HoverHandler {
        id: hoverHandler

        onHoveredChanged: ToastManager.setPaused(root.toastId, hoverHandler.hovered)
    }

    NumberAnimation on x {
        from: root.enterOffset
        to: 0
        duration: Theme.duration(root.enterDuration)
        easing.type: Easing.OutBack
        running: true
    }

    Row {
        id: contentRow

        x: root.paddingLeft
        y: root.paddingTop
        spacing: root.gap

        Rectangle {
            width: root.iconChip
            height: root.iconChip
            radius: width / 2
            anchors.verticalCenter: parent.verticalCenter
            color: Qt.alpha(root.typeColor(), root.chipTintAlpha)

            Icon {
                anchors.centerIn: parent
                name: root.typeIcon()
                size: root.iconSize
                color: root.typeColor()
            }
        }

        Text {
            width: root.width - root.paddingLeft - root.paddingRight - root.iconChip - root.closeSize - root.closePadding * 2 - root.gap * 2
            anchors.verticalCenter: parent.verticalCenter
            text: root.message
            color: Theme.textColor
            wrapMode: Text.WordWrap
            font.family: Theme.fontFamily
            font.pixelSize: root.textSize
            font.weight: Font.Medium
            lineHeight: root.lineHeight
            lineHeightMode: Text.ProportionalHeight
        }

        Rectangle {
            width: root.closeSize + root.closePadding * 2
            height: width
            radius: root.closeRadius
            anchors.verticalCenter: parent.verticalCenter
            color: closeArea.containsMouse ? Theme.tintMedium : "transparent"

            Icon {
                anchors.centerIn: parent
                name: "close"
                size: root.closeSize
                color: closeArea.containsMouse ? Theme.textColor : Theme.textMuted
            }

            MouseArea {
                id: closeArea

                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: ToastManager.remove(root.toastId)
            }
        }
    }

    Rectangle {
        id: countdown

        readonly property real fraction: root.duration > 0 ? root.remaining / root.duration : 0

        anchors.left: parent.left
        anchors.bottom: parent.bottom
        width: root.width * countdown.fraction
        height: root.countdownHeight
        color: root.typeColor()

        Behavior on width {
            NumberAnimation {
                duration: ToastManager.tickMs
                easing.type: Easing.Linear
            }
        }
    }
}
