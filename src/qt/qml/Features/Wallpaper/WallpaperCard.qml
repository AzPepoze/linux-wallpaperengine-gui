pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import Wpe.Controls
import Wpe.Theme

Item {
    id: root

    // ============================
    // Config
    // ============================
    readonly property int cardSize: 170
    readonly property int cardRadius: 15
    readonly property int borderWidth: 3
    readonly property int imageRadius: 12
    readonly property int hoverLift: 5
    readonly property int hoverDuration: 200
    readonly property int revealDuration: 350
    readonly property int staggerSlots: 10
    readonly property int staggerStep: 20
    readonly property int titlePadding: 5
    readonly property int titleBorder: 2
    readonly property int titleRadius: 10
    readonly property real titleWidthRatio: 0.9
    readonly property int titleHiddenBottom: -10
    readonly property int titleShownBottom: 10
    readonly property int titleFontSize: 14
    readonly property int badgeInset: 5
    readonly property int downloadButtonSize: 32
    readonly property int downloadButtonInset: 8
    readonly property int downloadIconSize: 18
    readonly property int progressLabelSize: 13
    readonly property int progressPercentSize: 29
    readonly property int placeholderIconSize: 80
    readonly property int errorIconSize: 36
    readonly property int badgeIconSize: 22
    readonly property int downloadedBadgeSize: 16
    readonly property real progressTintAlpha: 0.4
    readonly property real playlistTintAlpha: 0.1
    readonly property real glowRadius: 15
    readonly property color overlayFill: Qt.rgba(0, 0, 0, 0.4)

    // ============================
    // Inputs
    // ============================
    required property int index
    required property string folderId
    required property string title
    required property string preview
    required property bool approved
    required property bool isWorkshop

    property bool selected: false
    property bool inPlaylist: false
    property bool isSubscribed: false
    property bool isDownloaded: false
    property bool isDownloading: false
    property int percent: 0

    signal activated()
    signal doubleActivated()
    signal contextRequested(point position)
    signal downloadRequested()

    // ============================
    // State
    // ============================
    readonly property bool hovered: hover.containsMouse
    readonly property bool showDownloaded: root.isWorkshop && root.isDownloaded && root.isSubscribed
    readonly property bool showProgress: root.isWorkshop && root.isDownloading && !root.isDownloaded
    readonly property bool showDownloadButton: root.isWorkshop && !root.isSubscribed && !root.isDownloading
    readonly property int staggerDelay: Theme.performanceMode ? 0 : (root.index % root.staggerSlots) * root.staggerStep
    readonly property bool imageReady: image.status === Image.Ready
    readonly property bool imageFailed: image.status === Image.Error
    property bool revealed: false

    // ============================
    // Main logic
    // ============================
    width: root.cardSize
    height: root.cardSize
    transform: Translate {
        y: root.hovered ? -root.hoverLift : 0

        Behavior on y {
            NumberAnimation { duration: Theme.duration(root.hoverDuration) }
        }
    }

    Item {
        id: glow

        anchors.fill: parent
        anchors.margins: -root.glowRadius
        visible: root.selected || root.inPlaylist
        layer.enabled: visible
        layer.effect: MultiEffect {
            shadowEnabled: true
            shadowColor: root.selected ? Theme.shadowPrimaryGlow : Theme.playlistHighlight
            shadowBlur: 1.0
            blurMax: root.glowRadius
            shadowOpacity: 1
        }

        Rectangle {
            anchors.fill: parent
            anchors.margins: root.glowRadius
            radius: root.cardRadius
            color: "transparent"
            border.width: root.borderWidth
            border.color: root.selected ? Theme.btnPrimaryBg : Theme.playlistHighlightBorder
        }
    }

    Rectangle {
        id: face

        anchors.fill: parent
        radius: root.cardRadius
        color: Theme.itemBgTranslucent
        border.width: root.inPlaylist ? 2 : root.borderWidth
        border.color: root.selected ? Theme.btnPrimaryBg : (root.inPlaylist ? Theme.playlistHighlightBorder : "transparent")
        clip: true

        Rectangle {
            anchors.fill: parent
            color: Theme.playlistHighlight
            opacity: root.inPlaylist ? root.playlistTintAlpha : 0
            visible: root.inPlaylist
        }

        Rectangle {
            id: skeleton

            anchors.fill: parent
            anchors.margins: root.borderWidth
            radius: root.imageRadius
            color: Theme.bgSurfaceHover
            visible: root.preview.length > 0 && !root.revealed && !root.imageFailed && !Theme.performanceMode
            clip: true

            Rectangle {
                id: shimmer

                width: parent.width
                height: parent.height
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: "transparent" }
                    GradientStop { position: 0.5; color: Qt.rgba(1, 1, 1, 0.07) }
                    GradientStop { position: 1.0; color: "transparent" }
                }
                NumberAnimation on x {
                    from: -shimmer.width
                    to: skeleton.width
                    duration: 1400
                    loops: Animation.Infinite
                    running: skeleton.visible
                }
            }
        }

        Item {
            id: imageFrame

            anchors.fill: parent
            anchors.margins: root.borderWidth
            visible: root.preview.length > 0
            layer.enabled: true
            layer.effect: MultiEffect {
                maskEnabled: true
                maskSource: mask
                maskThresholdMin: 0.5
                maskSpreadAtMin: 1.0
            }

            Image {
                id: image

                anchors.fill: parent
                source: root.preview
                asynchronous: true
                cache: false
                fillMode: Image.PreserveAspectCrop
                sourceSize.width: root.cardSize - 2 * root.borderWidth
                sourceSize.height: root.cardSize - 2 * root.borderWidth
                opacity: root.revealed ? 1 : 0
                scale: root.revealed ? 1 : 0.97
                y: root.revealed ? 0 : 10

                Behavior on opacity { NumberAnimation { duration: Theme.duration(root.revealDuration) } }
                Behavior on scale { NumberAnimation { duration: Theme.duration(root.revealDuration) } }
                Behavior on y { NumberAnimation { duration: Theme.duration(root.revealDuration) } }
            }

            Item {
                id: mask

                anchors.fill: parent
                visible: false
                layer.enabled: true

                Rectangle {
                    anchors.fill: parent
                    radius: root.imageRadius
                    color: "white"
                }
            }
        }

        Timer {
            id: revealTimer

            interval: root.staggerDelay
            running: root.imageReady && !root.revealed
            onTriggered: root.revealed = true
        }

        Column {
            anchors.centerIn: parent
            visible: root.preview.length === 0
            spacing: 8

            Icon {
                anchors.horizontalCenter: parent.horizontalCenter
                name: "image_not_supported"
                size: root.placeholderIconSize
                color: Theme.textMuted
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "No Preview"
                color: Theme.textMuted
                opacity: 0.7
                font.family: Theme.fontFamily
                font.pixelSize: root.progressLabelSize
                font.weight: Font.DemiBold
                font.capitalization: Font.AllUppercase
            }
        }

        Icon {
            anchors.centerIn: parent
            visible: root.imageFailed
            name: "broken_image"
            size: root.errorIconSize
            color: Theme.textMuted
        }

        Icon {

            x: root.badgeInset
            y: root.badgeInset
            visible: root.approved
            name: "emoji_events"
            size: root.badgeIconSize
            color: "#ffd700"
        }

        DownloadedBadge {
            x: parent.width - width - root.badgeInset
            y: root.badgeInset
            visible: root.showDownloaded
            size: root.downloadedBadgeSize
        }

        Rectangle {
            id: progress

            anchors.fill: parent
            visible: root.showProgress
            color: root.overlayFill

            Rectangle {
                anchors.bottom: parent.bottom
                width: parent.width
                height: parent.height * root.percent / 100
                color: Theme.downloadProgress
                opacity: 0.8
            }

            Column {
                anchors.centerIn: parent
                spacing: 0

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    visible: root.percent > 0
                    text: root.percent + "%"
                    color: Theme.colorWhite
                    font.family: Theme.fontFamily
                    font.pixelSize: root.progressPercentSize
                    font.weight: Font.Black
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: root.percent === 0 ? "Queued" : "Downloading"
                    color: Theme.colorWhite
                    opacity: 0.9
                    font.family: Theme.fontFamily
                    font.pixelSize: root.progressLabelSize
                    font.weight: Font.Bold
                }
            }
        }

        Rectangle {
            id: downloadButton

            x: parent.width - width - root.downloadButtonInset
            y: root.downloadButtonInset
            width: root.downloadButtonSize
            height: root.downloadButtonSize
            radius: width / 2
            visible: root.showDownloadButton
            opacity: root.hovered ? 1 : 0
            color: downloadArea.containsMouse ? Theme.btnPrimaryBg : Qt.rgba(0, 0, 0, 0.85)
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.15)

            Icon {
                anchors.centerIn: parent
                name: "download"
                size: root.downloadIconSize
                color: Theme.colorWhite
            }

            MouseArea {
                id: downloadArea

                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.downloadRequested()
            }
        }

        Rectangle {
            id: titlePill

            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.round(root.cardSize * root.titleWidthRatio)
            height: titleText.implicitHeight + 2 * root.titlePadding + 2 * root.titleBorder
            anchors.bottom: parent.bottom
            anchors.bottomMargin: root.hovered ? root.titleShownBottom : root.titleHiddenBottom
            opacity: root.hovered && root.title.length > 0 ? 1 : 0
            radius: root.titleRadius
            color: Theme.textInverse
            border.width: root.titleBorder
            border.color: Theme.btnPrimaryBg

            Behavior on opacity { NumberAnimation { duration: Theme.duration(root.hoverDuration) } }
            Behavior on anchors.bottomMargin { NumberAnimation { duration: Theme.duration(root.hoverDuration) } }

            Text {
                id: titleText

                anchors.centerIn: parent
                width: parent.width - 2 * (root.titlePadding + root.titleBorder)
                horizontalAlignment: Text.AlignHCenter
                text: root.title
                color: Theme.textColor
                font.family: Theme.fontFamily
                font.pixelSize: root.titleFontSize
                elide: Text.ElideRight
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
