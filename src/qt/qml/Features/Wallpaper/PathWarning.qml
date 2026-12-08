import QtQuick
import Wpe.Controls
import Wpe.Theme
import "Strings.js" as Strings

Rectangle {
    id: root

    // ============================
    // Config
    // ============================
    readonly property var variants: ({
        workshop: {
            icon: "warning",
            titleKey: "warnings.path.workshopTitle",
            descKey: "warnings.path.workshopDesc",
            actionKey: "warnings.path.workshopAction",
            tint: Qt.rgba(220 / 255, 53 / 255, 69 / 255, 0.1),
            border: Qt.rgba(220 / 255, 53 / 255, 69 / 255, 0.3),
            iconColor: "#ff4d4d",
            actionBg: "#ff4d4d",
            actionText: Theme.colorWhite
        },
        assets: {
            icon: "info",
            titleKey: "warnings.path.assetsTitle",
            descKey: "warnings.path.assetsDesc",
            actionKey: "warnings.path.assetsAction",
            tint: Qt.rgba(1, 193 / 255, 7 / 255, 0.05),
            border: Qt.rgba(1, 193 / 255, 7 / 255, 0.2),
            iconColor: "#ffc107",
            actionBg: "#ffc107",
            actionText: Theme.colorBlack
        },
        we_config: {
            icon: "warning",
            titleKey: "warnings.path.weConfigTitle",
            descKey: "warnings.path.weConfigDesc",
            actionKey: "warnings.path.weConfigAction",
            tint: Qt.rgba(220 / 255, 53 / 255, 69 / 255, 0.1),
            border: Qt.rgba(220 / 255, 53 / 255, 69 / 255, 0.3),
            iconColor: "#ff4d4d",
            actionBg: "#ff4d4d",
            actionText: Theme.colorWhite
        }
    })
    readonly property int padding: 30
    readonly property int gap: 20
    readonly property int cornerRadius: Theme.radiusLg
    readonly property int actionPaddingX: 24
    readonly property int actionPaddingY: 10
    readonly property int actionRadius: Theme.radiusMd
    readonly property int animationDelay: 100
    readonly property int animationDuration: 400

    // ============================
    // State
    // ============================
    property string type: "workshop"
    property int delay: 0
    required property var i18n

    signal actionRequested()

    // ============================
    // Main logic
    // ============================
    readonly property var variant: variants[type] ?? variants.workshop

    width: parent ? parent.width : implicitWidth
    implicitHeight: row.implicitHeight + 2 * root.padding
    color: root.variant.tint
    border.width: 1
    border.color: root.variant.border
    radius: root.cornerRadius

    opacity: 0
    Component.onCompleted: opacity = 1
    Behavior on opacity {
        SequentialAnimation {
            PauseAnimation { duration: Theme.duration(root.delay) }
            NumberAnimation { duration: Theme.duration(root.animationDuration); easing.type: Easing.OutCubic }
        }
    }

    Row {
        id: row

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        anchors.margins: root.padding
        spacing: root.gap

        Icon {
            anchors.top: parent.top
            anchors.topMargin: 5
            name: root.variant.icon
            size: 48
            color: root.variant.iconColor
        }

        Column {
            width: row.width - 48 - root.gap
            spacing: 0

            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: Strings.tr(root.i18n, root.variant.titleKey)
                color: "#ffffff"
                font.family: Theme.fontFamily
                font.pixelSize: 24
                font.weight: Font.ExtraBold
                wrapMode: Text.WordWrap
            }

            Text {
                width: parent.width
                topPadding: 12
                bottomPadding: 20
                horizontalAlignment: Text.AlignHCenter
                text: Strings.tr(root.i18n, root.variant.descKey)
                color: Theme.textMuted
                font.family: Theme.fontFamily
                font.pixelSize: 18
                wrapMode: Text.WordWrap
                lineHeight: 1.8
                lineHeightMode: Text.ProportionalHeight
            }

            Rectangle {
                id: action

                anchors.horizontalCenter: parent.horizontalCenter
                implicitWidth: actionLabel.implicitWidth + 2 * root.actionPaddingX
                implicitHeight: actionLabel.implicitHeight + 2 * root.actionPaddingY
                radius: root.actionRadius
                color: root.variant.actionBg

                Text {
                    id: actionLabel

                    anchors.centerIn: parent
                    text: Strings.tr(root.i18n, root.variant.actionKey)
                    color: root.variant.actionText
                    font.family: Theme.fontFamily
                    font.weight: Font.Bold
                    font.pixelSize: 16
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.actionRequested()
                }
            }
        }
    }
}
