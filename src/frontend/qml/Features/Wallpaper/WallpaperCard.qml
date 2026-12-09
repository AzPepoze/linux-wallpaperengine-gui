pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import Qt5Compat.GraphicalEffects
import QtQuick.Shapes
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
    readonly property int warpDuration: 300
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
    readonly property int waveHeight: 20
    readonly property int waveDuration: 3000
    readonly property int waveDrop: 19
    readonly property int waveTileWidth: 1200
    readonly property int waveTileHeight: 120
    readonly property int fillDuration: 400
    readonly property int subscribeDuration: 250
    readonly property int downloadButtonIdleOffsetY: -4
    readonly property real subscribeIdleScale: 0.8
    readonly property real subscribeHoverScale: 1.1
    readonly property real subscribePressScale: 0.95
    readonly property int queuedIconSize: 32
    readonly property var hoverCurve: Theme.easeOutCurve
    readonly property var previewCurve: [0.22, 1, 0.36, 1, 1, 1]
    readonly property var cssEaseCurve: [0.25, 0.1, 0.25, 1, 1, 1]
    readonly property string wavePath: "M321.39,56.44c58-10.79,114.16-30.13,172-41.86,82.39-16.72,168.19-17.73,250.45-.39C823.78,31,906.67,72,985.66,92.83c70.05,18.48,146.53,26.09,214.34,3V120H0V27.35A600.21,600.21,0,0,0,321.39,56.44Z"

    // ============================
    // Inputs
    // ============================
    required property int index
    required property string folderId
    required property string title
    required property string preview
    required property bool approved
    required property bool isWorkshop
    required property bool previewIsThumb
    required property string poster
    required property string strip
    required property int stripFrameWidth
    required property int stripFrameHeight
    required property int stripFrameCount
    required property int stripFrameDurationMs
    required property int stripLoopCount

    property bool selected: false
    property bool inPlaylist: false
    property bool isSubscribed: false
    property bool isDownloaded: false
    property bool isDownloading: false
    property bool showDownload: false
    property int percent: 0

    signal activated()
    signal doubleActivated()
    signal contextMenuRequested(int index, real x, real y)
    signal downloadRequested()

    // ============================
    // State
    // ============================
    readonly property bool hovered: hover.containsMouse
    readonly property bool showDownloaded: root.isWorkshop && root.isDownloaded && root.isSubscribed
    readonly property bool showProgress: root.isWorkshop && root.isDownloading && !root.isDownloaded
    readonly property bool showDownloadButton: root.showDownload && !root.isSubscribed && !root.isDownloading
    readonly property int staggerDelay: Theme.performanceMode ? 0 : (root.index % root.staggerSlots) * root.staggerStep
    readonly property bool imageReady: image.status === Image.Ready
    readonly property bool imageFailed: image.status === Image.Error
    readonly property var scrollView: GridView.view
    readonly property bool warpOn: root.scrollView ? root.scrollView.warpActive === true : false
    property real _lastX: NaN
    property real _lastY: NaN
    property bool revealed: false

    // ============================
    // Main logic
    // ============================
    width: root.cardSize
    height: root.cardSize
    transform: [
        Translate {
            id: warpShift
        },
        Translate {
            y: root.hovered ? -root.hoverLift : 0

            Behavior on y {
                NumberAnimation {
                    duration: Theme.duration(root.hoverDuration)
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: root.hoverCurve
                }
            }
        }
    ]

    function warpFlip() {
        const dx = isNaN(root._lastX) ? 0 : root._lastX - root.x
        const dy = isNaN(root._lastY) ? 0 : root._lastY - root.y
        root._lastX = root.x
        root._lastY = root.y
        const viewport = root.scrollView ? root.scrollView.height : 0
        if (!root.warpOn || Theme.performanceMode || Math.abs(dx) + Math.abs(dy) === 0 || Math.abs(dx) > viewport || Math.abs(dy) > viewport)
            return
        warpShift.x += dx
        warpShift.y += dy
        warpAnimation.restart()
    }

    onXChanged: root.warpFlip()
    onYChanged: root.warpFlip()

    function resetItemState() {
        warpAnimation.stop()
        warpShift.x = 0
        warpShift.y = 0
        root._lastX = NaN
        root._lastY = NaN
        root.revealed = false
    }

    GridView.onReused: root.resetItemState()

    ParallelAnimation {
        id: warpAnimation

        NumberAnimation {
            target: warpShift
            property: "x"
            to: 0
            duration: Theme.duration(root.warpDuration)
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Theme.bezierCurve
        }
        NumberAnimation {
            target: warpShift
            property: "y"
            to: 0
            duration: Theme.duration(root.warpDuration)
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Theme.bezierCurve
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
            layer.effect: OpacityMask {
                maskSource: mask
            }

            AnimatedPreviewImage {
                id: image

                anchors.fill: parent
                source: root.preview
                posterSource: root.poster
                stripSource: root.strip
                stripFrameWidth: root.stripFrameWidth
                stripFrameHeight: root.stripFrameHeight
                stripFrameCount: root.stripFrameCount
                stripFrameDurationMs: root.stripFrameDurationMs
                stripLoops: root.stripLoopCount
                asynchronous: true
                animate: root.previewIsThumb
                cache: root.previewIsThumb
                fillMode: Image.PreserveAspectCrop
                sourceSize.width: root.cardSize - 2 * root.borderWidth
                sourceSize.height: root.cardSize - 2 * root.borderWidth
                opacity: root.revealed ? 1 : 0
                scale: root.revealed ? 1 : 0.97
                y: root.revealed ? 0 : 10

                Behavior on opacity { NumberAnimation { duration: Theme.duration(root.revealDuration); easing.type: Easing.BezierSpline; easing.bezierCurve: root.cssEaseCurve } }
                Behavior on scale { NumberAnimation { duration: Theme.duration(root.revealDuration); easing.type: Easing.BezierSpline; easing.bezierCurve: root.previewCurve } }
                Behavior on y { NumberAnimation { duration: Theme.duration(root.revealDuration); easing.type: Easing.BezierSpline; easing.bezierCurve: root.previewCurve } }
            }

        }

        Rectangle {
            id: mask

            anchors.fill: imageFrame
            visible: false
            radius: root.imageRadius
            color: "white"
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

        ApprovedBadge {
            x: root.badgeInset
            y: root.badgeInset
            visible: root.approved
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

            Item {
                id: waveFill

                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                height: parent.height * root.percent / 100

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
                anchors.centerIn: parent
                spacing: 0

                Icon {
                    anchors.horizontalCenter: parent.horizontalCenter
                    visible: root.percent === 0
                    name: "hourglass_empty"
                    size: root.queuedIconSize
                    color: Theme.colorWhite
                }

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
            y: root.downloadButtonInset + (root.hovered || downloadArea.containsMouse ? 0 : root.downloadButtonIdleOffsetY)
            width: root.downloadButtonSize
            height: root.downloadButtonSize
            radius: width / 2
            visible: root.showDownloadButton
            opacity: root.hovered ? 1 : 0
            scale: downloadArea.pressed ? root.subscribePressScale : (downloadArea.containsMouse ? root.subscribeHoverScale : (root.hovered ? 1 : root.subscribeIdleScale))
            color: downloadArea.containsMouse ? Theme.btnPrimaryBg : Qt.rgba(0, 0, 0, 0.85)
            border.width: 1
            border.color: downloadArea.containsMouse ? Theme.btnPrimaryHoverBg : Qt.rgba(1, 1, 1, 0.15)

            Behavior on opacity { NumberAnimation { duration: Theme.duration(root.subscribeDuration); easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.springCurve } }
            Behavior on scale { NumberAnimation { duration: Theme.duration(root.subscribeDuration); easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.springCurve } }
            Behavior on y { NumberAnimation { duration: Theme.duration(root.subscribeDuration); easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.springCurve } }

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

            Behavior on opacity { NumberAnimation { duration: Theme.duration(root.hoverDuration); easing.type: Easing.BezierSpline; easing.bezierCurve: root.cssEaseCurve } }
            Behavior on anchors.bottomMargin { NumberAnimation { duration: Theme.duration(root.hoverDuration); easing.type: Easing.BezierSpline; easing.bezierCurve: root.cssEaseCurve } }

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
            if (mouse.button === Qt.RightButton) {
                const point = root.mapToItem(null, mouse.x, mouse.y)
                root.contextMenuRequested(root.index, point.x, point.y)
            } else
                root.activated()
        }
        onDoubleClicked: (mouse) => {
            if (mouse.button === Qt.LeftButton)
                root.doubleActivated()
        }
    }
}
