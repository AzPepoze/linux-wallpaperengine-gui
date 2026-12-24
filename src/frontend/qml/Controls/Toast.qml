import QtQuick
import QtQuick.Effects
import LwpeGui.Theme

Item {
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
    property Item backdropSource: null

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
    readonly property int radius: Theme.radiusLg
    readonly property int enterOffset: 24
    readonly property int enterDuration: 300
    readonly property int enterFadeDuration: 200
    readonly property int exitDuration: 200
    readonly property int shadowBlurMax: 24
    readonly property int shadowOffset: 8
    readonly property color shadowColor: Qt.rgba(0, 0, 0, 0.3)
    readonly property int backdropBlurMax: 12
    readonly property color hoverBorderColor: Qt.rgba(255 / 255, 255 / 255, 255 / 255, 0.16)
    readonly property real chipTintAlpha: 0.15
    readonly property real textSize: 14
    readonly property real lineHeightRatio: 1.4

    // ============================
    // State
    // ============================
    property real progress: 1
    property bool closing: false
    property rect backdropRect: Qt.rect(0, 0, 0, 0)
    readonly property bool hovered: hoverHandler.hovered
    readonly property bool entering: enterFly.running || enterFade.running
    readonly property color borderColor: root.hovered ? root.hoverBorderColor : Theme.borderColor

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

    function startEnter() {
        if (Theme.performanceMode) {
            root.opacity = 0
            enterFade.start()
            return
        }
        root.opacity = 1
        enterFly.start()
    }

    function startExit() {
        if (root.closing)
            return
        root.closing = true
        drain.stop()
        if (Theme.performanceMode) {
            exitFade.start()
            return
        }
        exitMove.start()
        exitFade.start()
    }

    function startDrain() {
        if (root.duration <= 0 || root.closing) {
            root.progress = 0
            return
        }
        if (root.paused || root.hovered)
            return
        drain.from = root.progress
        drain.duration = Math.max(1, root.remaining)
        drain.restart()
    }

    function updateDrainState() {
        if (root.closing)
            return
        if (root.paused || root.hovered)
            drain.pause()
        else
            root.startDrain()
    }

    function updateBackdropRect() {
        if (!root.backdropSource) {
            root.backdropRect = Qt.rect(0, 0, 0, 0)
            return
        }
        const origin = root.mapToItem(root.backdropSource, 0, 0)
        root.backdropRect = Qt.rect(origin.x, origin.y, root.width, root.height)
    }

    // ============================
    // Animations
    // ============================
    NumberAnimation {
        id: enterFly

        target: root
        property: "x"
        from: root.enterOffset
        to: 0
        duration: Theme.duration(root.enterDuration)
        easing.type: Easing.OutBack
    }

    EasedAnimation {
        id: enterFade

        target: root
        property: "opacity"
        from: 0
        to: 1
        duration: Theme.duration(root.enterFadeDuration)
    }

    NumberAnimation {
        id: exitMove

        target: root
        property: "x"
        to: root.enterOffset
        duration: Theme.duration(root.exitDuration)
        easing.type: Easing.InCubic
    }

    NumberAnimation {
        id: exitFade

        target: root
        property: "opacity"
        to: 0
        duration: Theme.duration(root.exitDuration)
        easing.type: Easing.InCubic
        onFinished: ToastManager.finish(root.toastId)
    }

    NumberAnimation {
        id: drain

        target: root
        property: "progress"
        to: 0
        easing.type: Easing.Linear
    }

    // ============================
    // Main logic
    // ============================
    implicitWidth: Math.max(root.minWidth, Math.min(root.maxWidth, contentRow.implicitWidth + root.paddingLeft + root.paddingRight))
    implicitHeight: Math.max(contentRow.implicitHeight, root.iconChip) + root.paddingTop + root.paddingBottom
    x: Theme.performanceMode ? 0 : root.enterOffset
    opacity: 0
    layer.enabled: true
    layer.effect: MultiEffect {
        shadowEnabled: true
        shadowBlur: 1
        shadowOpacity: 1
        shadowHorizontalOffset: 0
        shadowVerticalOffset: root.shadowOffset
        shadowColor: root.shadowColor
        blurMax: root.shadowBlurMax
    }

    ShaderEffectSource {
        id: backdropTexture

        anchors.fill: parent
        sourceItem: root.backdropSource
        sourceRect: root.backdropRect
        hideSource: false
        live: root.backdropSource !== null && root.visible
        visible: false
    }

    MultiEffect {
        id: backdropBlur

        anchors.fill: parent
        source: backdropTexture
        visible: root.backdropSource !== null
        blurEnabled: true
        blur: 1.0
        blurMax: root.backdropBlurMax
        autoPaddingEnabled: false
        maskEnabled: true
        maskSource: cardMask
    }

    Rectangle {
        id: cardMask

        anchors.fill: parent
        radius: root.radius
        layer.enabled: true
        visible: false
    }

    Rectangle {
        id: card

        anchors.fill: parent
        radius: root.radius
        color: Qt.alpha(Theme.bgOverlay, 1)
        border.width: root.borderWidth
        border.color: root.borderColor
        clip: true

        Behavior on border.color {
            EasedColorAnimation { duration: Theme.durationBase }
        }

        HoverHandler {
            id: hoverHandler

            onHoveredChanged: ToastManager.setPaused(root.toastId, hoverHandler.hovered)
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
                objectName: "messageText"
                width: root.width - root.paddingLeft - root.paddingRight - root.iconChip - root.closeSize - root.closePadding * 2 - root.gap * 2
                anchors.verticalCenter: parent.verticalCenter
                text: root.message
                color: Theme.textColor
                wrapMode: Text.WordWrap
                font.family: Theme.fontFamily
                font.pixelSize: root.textSize
                font.weight: Font.Medium
                lineHeightMode: Text.FixedHeight
                lineHeight: Math.round(font.pixelSize * root.lineHeightRatio)
                verticalAlignment: Text.AlignVCenter
                height: Math.max(root.iconChip, contentHeight)
            }

            Rectangle {
                width: root.closeSize + root.closePadding * 2
                height: width
                radius: root.closeRadius
                anchors.verticalCenter: parent.verticalCenter
                color: closeArea.containsMouse ? Theme.tintMedium : "transparent"

                Behavior on color {
                    EasedColorAnimation { duration: Theme.durationBase }
                }

                Accessible.name: Strings.t("ui.close")

                Icon {
                    anchors.centerIn: parent
                    name: "close"
                    size: root.closeSize
                    color: closeArea.containsMouse ? Theme.textColor : Theme.textMuted

                    Behavior on color {
                        EasedColorAnimation { duration: Theme.durationBase }
                    }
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

            objectName: "countdown"
            x: root.radius
            anchors.bottom: parent.bottom
            width: (card.width - root.radius * 2) * root.progress
            height: root.countdownHeight
            radius: height / 2
            color: root.typeColor()
        }
    }

    Connections {
        target: ToastManager

        function onCloseRequested(toastId) {
            if (toastId === root.toastId)
                root.startExit()
        }
    }

    Connections {
        target: root.parent

        function onXChanged() { root.updateBackdropRect() }
        function onYChanged() { root.updateBackdropRect() }
    }

    onPausedChanged: root.updateDrainState()
    onHoveredChanged: root.updateDrainState()
    onXChanged: root.updateBackdropRect()
    onYChanged: root.updateBackdropRect()
    onWidthChanged: root.updateBackdropRect()
    onHeightChanged: root.updateBackdropRect()
    onBackdropSourceChanged: root.updateBackdropRect()

    Component.onCompleted: {
        root.updateBackdropRect()
        root.startEnter()
        root.startDrain()
    }
}
