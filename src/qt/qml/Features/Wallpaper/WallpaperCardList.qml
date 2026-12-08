pragma ComponentBehavior: Bound

import QtQuick
import Wpe.Controls
import Wpe.Theme
import "Format.js" as Format

Rectangle {
    id: root

    // ============================
    // Config
    // ============================
    readonly property int thumbSize: 110
    readonly property int thumbRadius: 8
    readonly property int paddingX: 16
    readonly property int paddingY: 12
    readonly property int gap: 16
    readonly property int cornerRadius: 8
    readonly property int maxTags: 3
    readonly property int actionSize: 36
    readonly property int revealDuration: 350
    readonly property int hoverDuration: 150
    readonly property int staggerSlots: 10
    readonly property int staggerStep: 20
    readonly property real tintAlpha: 0.02
    readonly property real downloadedAlpha: 0.35
    readonly property color downloadedColor: "#4caf50"
    readonly property int titleSize: 18
    readonly property int metaSize: 14
    readonly property int typeBadgeSize: 12
    readonly property int iconSize: 22

    // ============================
    // Inputs
    // ============================
    required property int index
    required property string folderId
    required property string title
    required property string preview
    required property bool approved
    required property bool isWorkshop
    required property var tags
    required property string type

    property bool selected: false
    property bool inPlaylist: false
    property bool isSubscribed: false
    property bool isDownloaded: false
    property bool isDownloading: false
    property int percent: 0
    property string author: ""
    property real views: 0
    property real subscriptions: 0
    property real fileSize: 0

    signal activated()
    signal doubleActivated()
    signal contextRequested(point position)
    signal downloadRequested()

    // ============================
    // State
    // ============================
    readonly property bool hovered: hover.containsMouse
    readonly property bool showDownloaded: root.isWorkshop && root.isDownloaded
    readonly property bool showProgress: root.isWorkshop && root.isDownloading && !root.isDownloaded
    readonly property bool showSubscribed: root.isWorkshop && root.isSubscribed && !root.isDownloaded && !root.isDownloading
    readonly property bool showSubscribeButton: root.isWorkshop && !root.isSubscribed && !root.isDownloading
    readonly property bool showActive: !root.isWorkshop && root.selected
    readonly property bool hasPreview: root.preview.length > 0
    readonly property int staggerDelay: Theme.performanceMode ? 0 : (root.index % root.staggerSlots) * root.staggerStep
    readonly property bool imageFailed: image.status === Image.Error
    property bool revealed: false
    readonly property color textColor: root.selected ? Theme.colorWhite : Theme.textColor
    readonly property color mutedColor: root.selected ? Qt.rgba(1, 1, 1, 0.9) : Theme.textMuted

    // ============================
    // Main logic
    // ============================
    width: parent ? parent.width : implicitWidth
    implicitHeight: content.implicitHeight + 2 * root.paddingY
    radius: root.cornerRadius
    color: root.selected ? Theme.btnPrimaryBg : (hovered ? Theme.bgSurfaceHover : Qt.rgba(1, 1, 1, root.tintAlpha))
    border.width: 1
    border.color: root.selected ? Theme.btnPrimaryBg : (hovered ? Theme.borderColorHover : Theme.borderColor)
    Behavior on color { ColorAnimation { duration: root.hoverDuration } }

    Rectangle {
        anchors.fill: parent
        visible: root.isWorkshop && root.isDownloaded && !root.selected
        radius: root.cornerRadius
        color: "transparent"
        border.width: 1
        border.color: Qt.rgba(root.downloadedColor.r, root.downloadedColor.g, root.downloadedColor.b, root.downloadedAlpha)
    }

    Row {
        id: content

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        anchors.leftMargin: root.paddingX
        anchors.rightMargin: root.paddingX
        spacing: root.gap

        Rectangle {
            id: thumb

            width: root.thumbSize
            height: root.thumbSize
            radius: root.thumbRadius
            color: Qt.rgba(0, 0, 0, 0.2)
            clip: true

            Image {
                id: image

                anchors.fill: parent
                source: root.preview
                asynchronous: true
                cache: false
                fillMode: Image.PreserveAspectCrop
                sourceSize.width: root.thumbSize
                sourceSize.height: root.thumbSize
                opacity: root.revealed ? 1 : 0
                x: root.revealed ? 0 : -8
                scale: root.revealed ? 1 : 0.98

                Behavior on opacity { NumberAnimation { duration: Theme.duration(root.revealDuration) } }
                Behavior on x { NumberAnimation { duration: Theme.duration(root.revealDuration) } }
                Behavior on scale { NumberAnimation { duration: Theme.duration(root.revealDuration) } }
            }

            Timer {
                interval: root.staggerDelay
                running: image.status === Image.Ready && !root.revealed
                onTriggered: root.revealed = true
            }

            Icon {
                anchors.centerIn: parent
                visible: !root.hasPreview
                name: "image_not_supported"
                size: root.iconSize
                color: Theme.textMuted
            }

            Icon {
                anchors.centerIn: parent
                visible: root.imageFailed
                name: "broken_image"
                size: 20
                color: Theme.textMuted
            }

            DownloadedBadge {
                x: parent.width - width - 5
                y: 5
                visible: root.showDownloaded
                size: 14
            }

            Icon {
                x: 5
                y: 5
                visible: root.approved
                name: "emoji_events"
                size: 22
                color: "#ffd700"
            }
        }

        Column {
            width: content.width - root.thumbSize - root.gap - actions.width - root.gap
            spacing: 8

            Text {
                width: parent.width
                text: root.title
                elide: Text.ElideRight
                color: root.textColor
                font.family: Theme.fontFamily
                font.pixelSize: root.titleSize
                font.weight: Font.DemiBold
            }

            Row {
                spacing: 12
                visible: !root.isWorkshop

                Text {
                    id: typeBadge

                    readonly property int padX: 8
                    readonly property int padY: 2
                    width: implicitWidth + 2 * padX
                    height: implicitHeight + 2 * padY
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    text: root.type.length > 0 ? root.type : "Local"
                    color: root.selected ? Theme.btnPrimaryBg : Theme.colorWhite
                    font.family: Theme.fontFamily
                    font.pixelSize: root.typeBadgeSize
                    font.weight: Font.Bold
                    font.capitalization: Font.AllUppercase
                    padding: 0
                    leftPadding: padX
                    rightPadding: padX
                    topPadding: padY
                    bottomPadding: padY

                    Rectangle {
                        anchors.fill: parent
                        z: -1
                        radius: 4
                        color: root.selected ? Theme.colorWhite : Theme.btnPrimaryBg
                    }
                }

                Row {
                    spacing: 6
                    visible: root.tags.length > 0

                    Repeater {
                        model: root.tags.slice(0, root.maxTags)

                        Text {
                            required property string modelData

                            leftPadding: 8
                            rightPadding: 8
                            topPadding: 2
                            bottomPadding: 2
                            text: modelData
                            color: root.textColor
                            font.family: Theme.fontFamily
                            font.pixelSize: root.metaSize

                            Rectangle {
                                anchors.fill: parent
                                z: -1
                                radius: 4
                                color: root.selected ? Qt.rgba(1, 1, 1, 0.2) : Theme.tintMedium
                            }
                        }
                    }
                }
            }

            Row {
                spacing: 6
                visible: root.isWorkshop

                Icon {
                    name: "person"
                    size: 14
                    color: root.mutedColor
                }

                Text {
                    width: Math.min(implicitWidth, content.width)
                    text: root.author.length > 0 ? root.author : "Unknown"
                    color: root.mutedColor
                    elide: Text.ElideRight
                    font.family: Theme.fontFamily
                    font.pixelSize: root.metaSize
                }
            }

            Row {
                spacing: 12
                visible: root.isWorkshop

                StatItem {
                    iconName: "visibility"
                    label: Format.localeNumber(root.views)
                    textColor: root.textColor
                    fillColor: root.selected ? Qt.rgba(1, 1, 1, 0.2) : Qt.rgba(1, 1, 1, 0.05)
                }

                StatItem {
                    iconName: "favorite"
                    label: Format.localeNumber(root.subscriptions)
                    textColor: root.textColor
                    fillColor: root.selected ? Qt.rgba(1, 1, 1, 0.2) : Qt.rgba(1, 1, 1, 0.05)
                }

                StatItem {
                    visible: root.fileSize > 0
                    iconName: "description"
                    label: Format.bytes(root.fileSize)
                    textColor: root.textColor
                    fillColor: root.selected ? Qt.rgba(1, 1, 1, 0.2) : Qt.rgba(1, 1, 1, 0.05)
                }
            }
        }

        Item {
            id: actions

            width: root.actionSize
            height: root.actionSize
            anchors.verticalCenter: parent.verticalCenter

            Icon {
                anchors.centerIn: parent
                visible: root.showDownloaded
                name: "cloud_done"
                size: root.iconSize
                color: root.textColor
            }

            Icon {
                anchors.centerIn: parent
                visible: root.showSubscribed
                name: "cloud_download"
                size: root.iconSize
                color: root.textColor
            }

            Icon {
                anchors.centerIn: parent
                visible: root.showActive
                name: "play_circle"
                size: 24
                color: root.textColor
            }

            Text {
                anchors.centerIn: parent
                visible: root.showProgress
                text: root.percent === 0 ? "" : root.percent + "%"
                color: root.textColor
                font.family: Theme.fontFamily
                font.pixelSize: root.metaSize
                font.weight: Font.Black
            }

            Rectangle {
                id: subscribeButton

                anchors.centerIn: parent
                width: root.actionSize
                height: root.actionSize
                radius: width / 2
                visible: root.showSubscribeButton
                color: "transparent"
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.3)

                Icon {
                    anchors.centerIn: parent
                    name: "add"
                    size: root.iconSize
                    color: root.textColor
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.downloadRequested()
                }
            }
        }
    }

    MouseArea {
        id: hover

        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: (mouse) => {
            if (mouse.button === Qt.RightButton)
                root.contextRequested(root.mapToItem(null, mouse.x, mouse.y))
            else
                root.activated()
        }
        onDoubleClicked: (mouse) => {
            if (mouse.button === Qt.LeftButton)
                root.doubleActivated()
        }
    }
}
