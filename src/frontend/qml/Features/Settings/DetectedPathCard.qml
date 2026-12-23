import QtQuick
import LwpeGui.Theme
import LwpeGui.Controls

Rectangle {
    id: root

    // ============================
    // Config
    // ============================

    required property bool valid
    required property string path
    required property string emptyText
    required property var tr
    readonly property int padding: 16
    readonly property int gap: 12
    readonly property int textSize: 14
    readonly property int badgePaddingX: 10
    readonly property int badgePaddingY: 4
    readonly property int iconSize: 14
    readonly property int pathPaddingX: 10
    readonly property int pathPaddingY: 8
    readonly property color validColor: "#81c784"
    readonly property color invalidColor: "#e57373"
    readonly property color validFill: Qt.rgba(40 / 255, 167 / 255, 69 / 255, 0.15)
    readonly property color invalidFill: Qt.rgba(220 / 255, 53 / 255, 69 / 255, 0.15)
    readonly property color validBorder: Qt.rgba(40 / 255, 167 / 255, 69 / 255, 0.2)
    readonly property color invalidBorder: Qt.rgba(220 / 255, 53 / 255, 69 / 255, 0.2)
    readonly property color invalidCardBorder: Qt.rgba(220 / 255, 53 / 255, 69 / 255, 0.3)
    readonly property color invalidCardFill: Qt.rgba(220 / 255, 53 / 255, 69 / 255, 0.02)

    // ============================
    // Helpers
    // ============================

    signal openRequested()

    // ============================
    // Main logic
    // ============================

    width: parent ? parent.width : 0
    height: content.implicitHeight + root.padding * 2
    radius: Theme.radiusLg
    color: root.valid ? Qt.alpha(Theme.primaryRawRgb, hover.hovered ? 0.05 : 0.03) : root.invalidCardFill

    Behavior on color {
        EasedColorAnimation { duration: Theme.durationBase }
    }

    border.width: 1
    border.color: root.valid ? (hover.hovered ? Theme.borderColorHover : Theme.borderColor) : root.invalidCardBorder

    Behavior on border.color {
        EasedColorAnimation { duration: Theme.durationBase }
    }

    HoverHandler {
        id: hover
    }

    Column {
        id: content

        x: root.padding
        y: root.padding
        width: root.width - root.padding * 2
        spacing: root.gap

        Item {
            width: parent.width
            height: Math.max(badge.height, openButton.height)

            Rectangle {
                id: badge

                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                implicitWidth: badgeRow.implicitWidth + root.badgePaddingX * 2
                implicitHeight: badgeRow.implicitHeight + root.badgePaddingY * 2
                radius: Theme.radiusSm
                color: root.valid ? root.validFill : root.invalidFill

                Behavior on color {
                    EasedColorAnimation { duration: Theme.durationBase }
                }

                border.width: 1
                border.color: root.valid ? root.validBorder : root.invalidBorder

                Behavior on border.color {
                    EasedColorAnimation { duration: Theme.durationBase }
                }

                Row {
                    id: badgeRow

                    x: root.badgePaddingX
                    y: root.badgePaddingY
                    spacing: 6

                    Icon {
                        name: root.valid ? "check_circle" : "error"
                        size: root.iconSize
                        color: root.valid ? root.validColor : root.invalidColor

                        Behavior on color {
                            EasedColorAnimation { duration: Theme.durationBase }
                        }
                    }

                    Text {
                        text: root.tr(root.valid ? "settings.executable.currentlyActive" : "settings.executable.notDetected")
                        color: root.valid ? root.validColor : root.invalidColor

                        Behavior on color {
                            EasedColorAnimation { duration: Theme.durationBase }
                        }
                        font.family: Theme.fontFamily
                        font.pixelSize: root.textSize
                        font.weight: Font.Medium
                    }
                }
            }

            Button {
                id: openButton

                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                visible: root.valid
                variant: "ghost"
                onClicked: root.openRequested()

                Icon {
                    name: "folder_open"
                    size: root.iconSize
                }

                Text {
                    text: root.tr("settings.executable.openFolder")
                    color: Theme.textColor
                    font.family: Theme.fontFamily
                    font.pixelSize: root.textSize
                    font.weight: Font.Medium
                }
            }
        }

        Column {
            width: parent.width
            spacing: 4

            Text {
                text: root.tr("settings.executable.detectedPath")
                color: Theme.textMuted
                font.family: Theme.fontFamily
                font.pixelSize: root.textSize
                font.weight: Font.Medium
            }

            Rectangle {
                width: parent.width
                implicitHeight: pathText.implicitHeight + root.pathPaddingY * 2
                radius: Theme.radiusSm
                color: Qt.rgba(0, 0, 0, 0.2)
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.05)

                Text {
                    id: pathText

                    x: root.pathPaddingX
                    y: root.pathPaddingY
                    width: parent.width - root.pathPaddingX * 2
                    text: root.path !== "" ? root.path : root.emptyText
                    color: Theme.textColor
                    opacity: 0.9
                    font.family: Theme.fontFamilyMono
                    font.pixelSize: root.textSize
                    wrapMode: Text.WrapAnywhere
                }
            }
        }
    }
}
