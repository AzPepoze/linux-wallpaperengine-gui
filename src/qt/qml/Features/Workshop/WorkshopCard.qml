import QtQuick
import QtQuick.Shapes
import Wpe.Controls
import Wpe.Theme

Item {
    id: root

    // ============================
    // Config
    // ============================
    required property string fileId
    required property string title
    required property string previewUrl
    required property bool approved
    required property var store
    readonly property int cardSize: 170
    readonly property int borderWidth: 3
    readonly property int cornerRadius: 15
    readonly property int hoverLift: 5
    readonly property int hoverDuration: 200
    readonly property int previewDuration: 350
    readonly property int previewOffsetY: 10
    readonly property real previewStartScale: 0.97
    readonly property int shimmerDuration: 1400
    readonly property int badgeInset: 5
    readonly property int subscribeInset: 8
    readonly property int subscribeSize: 32
    readonly property int subscribeIconSize: 18
    readonly property int subscribeDuration: 250
    readonly property real subscribeHoverScale: 1.1
    readonly property real subscribeIdleScale: 0.8
    readonly property int brokenIconSize: 36
    readonly property int noPreviewIconSize: 80
    readonly property int queuedIconSize: 32
    readonly property int approvedIconSize: 22
    readonly property int titleInset: 10
    readonly property int titlePadding: 5
    readonly property int titleBorderWidth: 2
    readonly property int titleDuration: 200
    readonly property real titleWidthRatio: 0.9
    readonly property int titleSize: 14
    readonly property int percentSize: 29
    readonly property int labelSize: 13
    readonly property int waveHeight: 20
    readonly property int waveDuration: 3000
    readonly property int waveDrop: 19
    readonly property int waveTileWidth: 1200
    readonly property int waveTileHeight: 120
    readonly property int fillDuration: 400
    readonly property color overlayColor: Qt.rgba(0, 0, 0, 0.4)
    readonly property color subscribeColor: Qt.rgba(0, 0, 0, 0.85)
    readonly property color subscribeBorderColor: Qt.rgba(1, 1, 1, 0.15)
    readonly property string wavePath: "M321.39,56.44c58-10.79,114.16-30.13,172-41.86,82.39-16.72,168.19-17.73,250.45-.39C823.78,31,906.67,72,985.66,92.83c70.05,18.48,146.53,26.09,214.34,3V120H0V27.35A600.21,600.21,0,0,0,321.39,56.44Z"
    readonly property var download: root.store.stateFor(root.fileId)
    readonly property bool hasPreview: root.previewUrl !== ""
    readonly property bool canSubscribe: !root.download.isSubscribed && !root.download.isDownloading
    readonly property bool showProgress: root.download.isDownloading && !root.download.isDownloaded
    readonly property bool hovered: hoverArea.containsMouse

    // ============================
    // State
    // ============================
    property bool loaded: false
    property bool errored: false

    // ============================
    // Main logic
    // ============================
    width: root.cardSize
    height: root.cardSize

    Rectangle {
        id: card

        width: root.cardSize
        height: root.cardSize
        radius: root.cornerRadius
        color: Theme.itemBgTranslucent
        border.width: root.borderWidth
        border.color: "transparent"
        clip: true
        y: root.hovered ? -root.hoverLift : 0

        Behavior on y {
            NumberAnimation {
                duration: Theme.duration(root.hoverDuration)
            }
        }

        MouseArea {
            id: hoverArea

            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.NoButton
        }

        Item {
            id: preview

            anchors.fill: parent
            anchors.margins: root.borderWidth

            Image {
                id: thumb

                anchors.fill: parent
                visible: root.hasPreview
                source: root.previewUrl
                asynchronous: true
                cache: true
                fillMode: Image.PreserveAspectCrop
                sourceSize.width: root.cardSize
                sourceSize.height: root.cardSize
                opacity: root.loaded ? 1 : 0
                scale: root.loaded ? 1 : root.previewStartScale
                y: root.loaded ? 0 : root.previewOffsetY
                onStatusChanged: {
                    if (status === Image.Ready)
                        root.loaded = true
                    else if (status === Image.Error)
                        root.errored = true
                }

                Behavior on opacity {
                    NumberAnimation {
                        duration: Theme.duration(root.previewDuration)
                    }
                }
                Behavior on scale {
                    NumberAnimation {
                        duration: Theme.duration(root.previewDuration)
                    }
                }
                Behavior on y {
                    NumberAnimation {
                        duration: Theme.duration(root.previewDuration)
                    }
                }
            }

            Rectangle {
                id: skeleton

                anchors.fill: parent
                visible: root.hasPreview && !root.loaded && !root.errored
                color: Theme.bgSurfaceHover
                clip: true

                Rectangle {
                    id: shimmer

                    width: skeleton.width
                    height: skeleton.height
                    x: -width

                    gradient: Gradient {
                        orientation: Gradient.Horizontal

                        GradientStop { position: 0; color: "transparent" }
                        GradientStop { position: 0.5; color: Qt.rgba(1, 1, 1, 0.07) }
                        GradientStop { position: 1; color: "transparent" }
                    }

                    NumberAnimation on x {
                        from: -shimmer.width
                        to: skeleton.width
                        duration: root.shimmerDuration
                        loops: Animation.Infinite
                    }
                }
            }

            Rectangle {
                anchors.fill: parent
                visible: root.errored
                color: Theme.bgSurfaceHover

                Icon {
                    anchors.centerIn: parent
                    name: "broken_image"
                    size: root.brokenIconSize
                    color: Theme.textMuted
                }
            }

            Item {
                anchors.fill: parent
                visible: !root.hasPreview

                Rectangle {
                    anchors.fill: parent
                    color: Theme.bgSurfaceHover
                }

                Column {
                    height: childrenRect.height
                    anchors.centerIn: parent
                    spacing: 8

                    Icon {
                        anchors.horizontalCenter: parent.horizontalCenter
                        name: "image_not_supported"
                        size: root.noPreviewIconSize
                        color: Theme.textMuted
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "No Preview"
                        color: Theme.textMuted
                        opacity: 0.7
                        font.family: Theme.fontFamily
                        font.pixelSize: root.labelSize
                        font.weight: Font.DemiBold
                        font.capitalization: Font.AllUppercase
                    }
                }
            }

            Icon {
                x: root.badgeInset
                y: root.badgeInset
                visible: root.approved
                name: "emoji_events"
                size: root.approvedIconSize
                color: Theme.textColor
            }

            DownloadedBadge {
                anchors.top: parent.top
                anchors.right: parent.right
                anchors.topMargin: root.badgeInset
                anchors.rightMargin: root.badgeInset
                visible: root.download.isSubscribed && root.download.isDownloaded
                iconSize: 16
            }

            Item {
                id: progressOverlay

                anchors.fill: parent
                visible: root.showProgress

                Rectangle {
                    anchors.fill: parent
                    color: root.overlayColor
                }

                Item {
                    id: waveFill

                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    height: parent.height * root.download.percent / 100

                    Behavior on height {
                        NumberAnimation {
                            duration: Theme.duration(root.fillDuration)
                        }
                    }

                    Rectangle {
                        anchors.fill: parent
                        color: Theme.downloadProgress
                        opacity: 0.8
                    }

                    Shape {
                        id: wave

                        width: root.waveTileWidth
                        height: root.waveTileHeight
                        y: -root.waveDrop
                        transform: Scale {
                            xScale: waveFill.width * 2 / root.waveTileWidth
                            yScale: root.waveHeight / root.waveTileHeight
                        }

                        NumberAnimation on x {
                            from: 0
                            to: -waveFill.width
                            duration: Theme.duration(root.waveDuration)
                            loops: Animation.Infinite
                        }

                        ShapePath {
                            fillColor: Theme.downloadProgress
                            strokeColor: "transparent"

                            PathSvg {
                                path: root.wavePath
                            }
                        }
                    }
                }

                Column {
                    height: childrenRect.height
                    anchors.centerIn: parent

                    Icon {
                        anchors.horizontalCenter: parent.horizontalCenter
                        visible: root.download.percent === 0
                        name: "hourglass_empty"
                        size: root.queuedIconSize
                        color: Theme.colorWhite
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        visible: root.download.percent !== 0
                        text: root.download.percent + "%"
                        color: Theme.colorWhite
                        font.family: Theme.fontFamily
                        font.pixelSize: root.percentSize
                        font.weight: Font.Black
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: root.download.percent === 0 ? "Queued" : "Downloading"
                        color: Theme.colorWhite
                        opacity: 0.9
                        font.family: Theme.fontFamily
                        font.pixelSize: root.labelSize
                        font.weight: Font.Bold
                    }
                }
            }

            Rectangle {
                id: subscribeButton

                anchors.top: parent.top
                anchors.right: parent.right
                anchors.topMargin: root.subscribeInset
                anchors.rightMargin: root.subscribeInset
                visible: root.canSubscribe
                width: root.subscribeSize
                height: root.subscribeSize
                radius: width / 2
                color: subscribeArea.containsMouse ? Theme.btnPrimaryBg : root.subscribeColor
                border.width: 1
                border.color: subscribeArea.containsMouse ? Theme.btnPrimaryHoverBg : root.subscribeBorderColor
                opacity: root.hovered || subscribeArea.containsMouse ? 1 : 0
                scale: subscribeArea.containsMouse ? root.subscribeHoverScale : (root.hovered ? 1 : root.subscribeIdleScale)

                Behavior on opacity {
                    NumberAnimation {
                        duration: Theme.duration(root.subscribeDuration)
                    }
                }
                Behavior on scale {
                    NumberAnimation {
                        duration: Theme.duration(root.subscribeDuration)
                    }
                }

                Icon {
                    anchors.centerIn: parent
                    name: "download"
                    size: root.subscribeIconSize
                    color: Theme.colorWhite
                }

                MouseArea {
                    id: subscribeArea

                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.store.subscribe(root.fileId)
                }
            }
        }

        Rectangle {
            id: titleTag

            width: Math.round(card.width * root.titleWidthRatio)
            height: titleText.implicitHeight + root.titlePadding * 2 + root.titleBorderWidth * 2
            anchors.horizontalCenter: parent.horizontalCenter
            y: root.hovered ? card.height - root.titleInset - height : card.height + root.titleInset - height
            opacity: root.hovered ? 1 : 0
            radius: Theme.radiusMd
            color: Theme.textInverse
            border.width: root.titleBorderWidth
            border.color: Theme.btnPrimaryBg
            clip: true

            Behavior on y {
                NumberAnimation {
                    duration: Theme.duration(root.titleDuration)
                }
            }
            Behavior on opacity {
                NumberAnimation {
                    duration: Theme.duration(root.titleDuration)
                }
            }

            Text {
                id: titleText

                anchors.horizontalCenter: parent.horizontalCenter
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - root.titlePadding * 2 - root.titleBorderWidth * 2
                text: root.title || root.fileId
                color: Theme.textColor
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                maximumLineCount: 1
                font.family: Theme.fontFamily
                font.pixelSize: root.titleSize
            }
        }
    }
}
