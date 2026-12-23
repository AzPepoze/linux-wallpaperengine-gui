pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import LwpeGui.Controls
// This folder has its own Strings.js, which hides the shared Strings.
import LwpeGui.Controls as Shared
import LwpeGui.Theme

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
    readonly property int waveTileWidth: 1200
    readonly property int waveTileHeight: 120
    readonly property real backWaveOpacity: 0.5
    readonly property real fillOpacity: 0.8
    readonly property int backWaveRise: 6
    readonly property real backWaveDurationScale: 1.5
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
    readonly property bool hovered: hover.containsMouse || downloadArea.containsMouse
    readonly property bool showDownloaded: root.isWorkshop && root.isDownloaded && root.isSubscribed
    readonly property bool showProgress: root.isWorkshop && root.isDownloading && !root.isDownloaded
    readonly property bool showDownloadButton: root.showDownload && !root.isSubscribed && !root.isDownloading
    readonly property int staggerDelay: Theme.performanceMode ? 0 : (root.index % root.staggerSlots) * root.staggerStep
    readonly property bool imageReady: image.status === Image.Ready
    readonly property bool imageFailed: image.status === Image.Error
    readonly property bool previewIsRemote: root.preview.indexOf("http://") === 0 || root.preview.indexOf("https://") === 0
    readonly property bool previewIsGif: root.preview.toLowerCase().split(/[?#]/)[0].endsWith(".gif")
    readonly property bool animatePreview: root.previewIsGif || root.previewIsRemote
    readonly property var scrollView: GridView.view
    readonly property bool warpOn: root.scrollView ? root.scrollView.warpActive === true : false
    property real _lastX: NaN
    property real _lastY: NaN
    property bool revealed: false
    property bool _snapReveal: false
    property bool entered: false
    property bool _snapEnter: false
    readonly property bool highlighted: root.selected || root.inPlaylist
    readonly property color highlightColor: root.selected ? Theme.btnPrimaryBg : Theme.playlistHighlightBorder
    readonly property bool showSkeleton: !root.revealed && !root.imageFailed

    // ============================
    // Main logic
    // ============================
    width: root.cardSize
    height: root.cardSize
    opacity: root.entered ? 1 : 0

    Behavior on opacity {
        enabled: !root._snapEnter

        NumberAnimation { duration: Theme.duration(root.revealDuration); easing.type: Easing.BezierSpline; easing.bezierCurve: root.cssEaseCurve }
    }

    // Fades in on the next tick; a child timer dies with the delegate, unlike a pending Qt.callLater.
    Timer {
        id: enterTimer

        interval: 0
        onTriggered: root.entered = true
    }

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
        // Snap to the pre-reveal values instead of animating down from the stale frame.
        root._snapReveal = true
        root.revealed = false
        root._snapReveal = false
        root._snapEnter = true
        root.entered = false
        root._snapEnter = false
        enterTimer.restart()
    }

    Component.onCompleted: enterTimer.restart()

    // A card recycled in the middle of its slide would stay on screen until it is used again.
    GridView.onPooled: root.visible = false
    GridView.onReused: {
        root.visible = true
        root.resetItemState()
    }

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

    CardHighlight {
        shown: root.highlighted
        ringColor: root.highlightColor
        glowColor: root.selected ? Theme.shadowPrimaryGlow : Theme.playlistHighlight
        glowRadius: root.glowRadius
        radius: root.cardRadius
        ringWidth: root.borderWidth
    }

    Rectangle {
        id: face

        anchors.fill: parent
        radius: root.cardRadius
        color: Theme.itemBgTranslucent
        clip: true

        Rectangle {
            anchors.fill: parent
            color: Theme.playlistHighlight
            opacity: root.inPlaylist ? root.playlistTintAlpha : 0
            visible: opacity > 0

            Behavior on opacity { EasedAnimation { duration: Theme.duration(root.hoverDuration) } }
        }

        LoadingSkeleton {
            objectName: "cardSkeleton"

            anchors.fill: parent
            anchors.margins: root.borderWidth
            radius: root.imageRadius
            opacity: root.showSkeleton ? 1 : 0
            visible: root.showSkeleton || opacity > 0

            Behavior on opacity { EasedAnimation { duration: Theme.duration(root.revealDuration) } }
        }

        RoundedClip {
            anchors.fill: parent
            anchors.margins: root.borderWidth
            visible: root.preview.length > 0
            radius: root.imageRadius

            AnimatedPreviewImage {
                id: image
                objectName: "previewImage"

                anchors.fill: parent
                source: root.preview
                asynchronous: true
                animate: root.animatePreview
                cache: root.animatePreview
                fillMode: Image.PreserveAspectCrop
                sourceSize.width: root.cardSize - 2 * root.borderWidth
                sourceSize.height: root.cardSize - 2 * root.borderWidth
                opacity: root.revealed ? 1 : 0
                scale: root.revealed ? 1 : 0.97
                y: root.revealed ? 0 : 10

                Behavior on opacity {
                    enabled: !root._snapReveal

                    NumberAnimation { duration: Theme.duration(root.revealDuration); easing.type: Easing.BezierSpline; easing.bezierCurve: root.cssEaseCurve }
                }
                Behavior on scale {
                    enabled: !root._snapReveal

                    NumberAnimation { duration: Theme.duration(root.revealDuration); easing.type: Easing.BezierSpline; easing.bezierCurve: root.previewCurve }
                }
                Behavior on y {
                    enabled: !root._snapReveal

                    NumberAnimation { duration: Theme.duration(root.revealDuration); easing.type: Easing.BezierSpline; easing.bezierCurve: root.previewCurve }
                }
            }

        }

        Timer {
            id: revealTimer

            interval: root.staggerDelay
            running: root.imageReady && !root.revealed
            onTriggered: root.revealed = true
        }

        // A new source (or a reused delegate) drops back to loading: hide the image and show the skeleton again.
        Connections {
            target: image

            function onStatusChanged() {
                if (!root.imageReady)
                    root.revealed = false;
            }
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
                text: Shared.Strings.t("wallpaper.card.noPreview")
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
            opacity: root.showProgress ? 1 : 0
            visible: opacity > 0
            color: root.overlayFill

            Behavior on opacity { EasedAnimation { duration: Theme.durationBase } }
            layer.enabled: true
            layer.effect: MultiEffect {
                maskEnabled: true
                maskSource: progressMask
                maskThresholdMin: 0.5
                maskSpreadAtMin: 1
            }

            Item {
                id: waveFill

                clip: true
                opacity: root.fillOpacity
                layer.enabled: true
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                height: parent.height * root.percent / 100

                Behavior on height {
                    EasedAnimation {
                        duration: Theme.duration(root.fillDuration)
                    }
                }

                // Starts under the waves: a fill behind them would hide their edge.
                Rectangle {
                    anchors.fill: parent
                    anchors.topMargin: root.waveHeight + root.backWaveRise - 1
                    color: Theme.downloadProgress
                }

                component WaveLayer: Shape {
                    id: waveLayer

                    property bool reversed: false
                    property int durationMs: 0
                    property real yOffset: 0

                    width: root.waveTileWidth
                    height: root.waveTileHeight
                    y: waveLayer.yOffset
                    layer.enabled: true
                    layer.samples: 4
                    transform: Scale {
                        xScale: waveFill.width * 2 / root.waveTileWidth
                        yScale: root.waveHeight / root.waveTileHeight
                    }

                    NumberAnimation on x {
                        from: waveLayer.reversed ? -waveFill.width : 0
                        to: waveLayer.reversed ? 0 : -waveFill.width
                        duration: waveLayer.durationMs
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

                WaveLayer {
                    id: backWave

                    reversed: true
                    durationMs: Theme.duration(root.waveDuration * root.backWaveDurationScale)
                    yOffset: 0
                    opacity: root.backWaveOpacity
                }

                WaveLayer {
                    id: frontWave

                    reversed: false
                    durationMs: Theme.duration(root.waveDuration)
                    yOffset: root.backWaveRise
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
                    text: root.percent === 0 ? Shared.Strings.t("wallpaper.card.queued") : Shared.Strings.t("wallpaper.card.downloading")
                    color: Theme.colorWhite
                    opacity: 0.9
                    font.family: Theme.fontFamily
                    font.pixelSize: root.progressLabelSize
                    font.weight: Font.Bold
                }
            }

        }

        Rectangle {
            id: progressMask

            anchors.fill: progress
            visible: false
            layer.enabled: true
            radius: root.cardRadius
            color: "white"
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

        CardHighlight {
            shown: root.highlighted
            ringColor: root.highlightColor
            radius: root.cardRadius
            ringWidth: root.borderWidth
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

    // Above the card-wide hover area, so its clicks reach the button.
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

        Behavior on color {
            EasedColorAnimation { duration: Theme.durationBase }
        }

        Behavior on border.color {
            EasedColorAnimation { duration: Theme.durationBase }
        }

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
}
