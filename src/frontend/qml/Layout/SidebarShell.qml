import QtQuick
import QtQuick.Effects
import QtQuick.Window
import LwpeGui.Controls
import LwpeGui.Theme

Item {
    id: root

    objectName: "sidebarShell"

    // ============================
    // Config
    // ============================
    readonly property int minPanelWidth: 250
    readonly property int maxPanelWidth: 800
    readonly property int marginLeft: 20
    readonly property int radius: 15
    readonly property int shellPaddingX: 10
    readonly property int shellPaddingY: 5
    readonly property int contentPaddingX: 10
    readonly property int footerPaddingY: 10
    readonly property color panelColor: Theme.bgModal
    readonly property color panelOverlay: Qt.rgba(0, 0, 0, 0.3)
    readonly property color staticText: Qt.rgba(1, 1, 1, 0.87)
    readonly property color staticTextMuted: Qt.rgba(1, 1, 1, 0.4)
    readonly property color staticSurfaceHover: Qt.rgba(1, 1, 1, 0.15)
    readonly property int previewRadius: 20
    readonly property int previewMarginTop: 20
    readonly property int previewMarginBottom: 15
    readonly property int closeSize: 32
    readonly property int closeInset: 12
    readonly property int closeIconSize: 18
    readonly property int swapMs: 300
    readonly property int resizeHandleOffset: 40
    readonly property int hideBelowWidth: 900
    readonly property int loadingPadding: 24

    // ============================
    // State
    // ============================
    property bool hasContent: false
    property bool loading: false
    property string previewSource: ""
    property bool previewAnimated: false
    property string contentKey: ""
    property var tokens: null
    property bool resizing: false
    property string displayedContentKey: ""
    property bool displayedHasContent: false
    property string swapPhase: "idle"
    readonly property bool open: !Navigation.sidebarHidden
    readonly property bool windowNarrow: Window.width <= root.hideBelowWidth
    readonly property bool shown: root.open && !root.windowNarrow

    onContentKeyChanged: root.requestContentSwap()
    onHasContentChanged: root.requestContentSwap()

    Component.onCompleted: {
        root.displayedContentKey = root.contentKey;
        root.displayedHasContent = root.hasContent;
    }

    // ============================
    // Helpers
    // ============================
    function calculateWidth(sceneX) {
        return Window.width - sceneX - root.resizeHandleOffset
    }

    function tokenColor(key, fallback) {
        if (root.tokens === null || root.tokens[key] === undefined)
            return fallback;
        return Qt.color(root.tokens[key]);
    }

    function topBarColor() {
        if (root.tokens === null || !root.tokens.dynamic)
            return root.panelOverlay;
        const background = Qt.color(root.tokens.background);
        return Qt.rgba(background.r * 0.8, background.g * 0.8, background.b * 0.8, 1);
    }

    function forwardWheel(event) {
        contentWheel.handleWheel(event)
    }

    function requestContentSwap() {
        const unchanged = root.contentKey === root.displayedContentKey && root.hasContent === root.displayedHasContent;
        if (unchanged && root.swapPhase === "idle")
            return;
        if (swapSequence === undefined) {
            root.applySwapKey();
            return;
        }
        if (!root.shown) {
            swapSequence.stop();
            root.applySwapKey();
            root.swapPhase = "idle";
            swapItem.opacity = root.hasContent ? 0 : 1;
            if (root.hasContent)
                swapIn.start();
            return;
        }
        if (swapSequence.running && root.swapPhase === "out")
            return;
        swapIn.stop();
        swapSequence.stop();
        root.swapPhase = "out";
        swapSequence.start();
    }

    function applySwapKey() {
        root.displayedContentKey = root.contentKey;
        root.displayedHasContent = root.hasContent;
        root.swapPhase = "in";
    }

    // ============================
    // Main logic
    // ============================
    // Emitted when the X button is tapped; owners clear their selection, the panel stays open.
    signal clearRequested()

    property alias actions: actionsSlot.data
    property alias content: contentSlot.data
    property alias footer: footerSlot.data

    width: root.shown ? Navigation.sidebarWidth + root.marginLeft : 0
    clip: true

    Behavior on width {
        enabled: !root.resizing
        NumberAnimation { duration: Theme.durationSlow; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.bezierCurve }
    }

    Rectangle {
        id: panel

        objectName: "sidebarPanel"
        x: root.marginLeft
        y: 0
        width: Navigation.sidebarWidth
        height: root.height
        radius: root.radius
        color: root.displayedHasContent ? root.tokenColor("background", root.panelColor) : root.panelColor
        clip: true
        // Width animates open/close, so keep the panel painted while it shrinks instead of hiding it at once.
        visible: root.width > 0

        ResizeHandle {
            id: resizeHandle

            visible: root.width > 0
            position: "left"
            minWidth: root.minPanelWidth
            maxWidth: root.maxPanelWidth
            sidebarWidth: Navigation.sidebarWidth
            calculateWidth: root.calculateWidth
            onResized: Navigation.sidebarWidth = newWidth
            z: 10
        }

        Binding {
            target: root
            property: "resizing"
            value: resizeHandle.resizing
        }

        Item {
            id: body

            objectName: "sidebarBody"
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.bottom: footerArea.top
            anchors.leftMargin: root.shellPaddingX + root.contentPaddingX
            anchors.rightMargin: root.shellPaddingX + root.contentPaddingX
            anchors.topMargin: root.shellPaddingY

            SidebarEmpty {
                anchors.fill: parent
                visible: !root.displayedHasContent
                opacity: swapItem.opacity
                textColor: root.tokenColor("text", root.staticText)
                mutedColor: root.tokenColor("textMuted", root.staticTextMuted)
            }

            Flickable {
                id: scroller

                anchors.fill: parent
                visible: root.displayedHasContent
                clip: true
                contentWidth: width
                contentHeight: column.height

                Item {
                    id: swapItem

                    objectName: "sidebarSwapItem"
                    width: scroller.width
                    height: column.height
                    opacity: 1

                    EasedAnimation {
                        id: swapIn

                        target: swapItem
                        property: "opacity"
                        from: 0
                        to: 1
                        duration: Theme.duration(root.swapMs)
                    }

                    SequentialAnimation {
                        id: swapSequence

                        EasedAnimation {
                            target: swapItem
                            property: "opacity"
                            to: 0
                            duration: Theme.duration(root.swapMs)
                        }

                        ScriptAction {
                            script: root.applySwapKey()
                        }

                        EasedAnimation {
                            target: swapItem
                            property: "opacity"
                            from: 0
                            to: 1
                            duration: Theme.duration(root.swapMs)
                        }

                        ScriptAction {
                            script: root.swapPhase = "idle"
                        }
                    }

                    Column {
                        id: column

                        width: parent.width

                        Item {
                            width: 1
                            height: preview.visible ? root.previewMarginTop : 0
                        }

                        Item {
                            width: parent.width
                            height: width
                            visible: root.previewSource !== ""

                            LoadingSkeleton {
                                objectName: "sidebarPreviewSkeleton"

                                anchors.fill: parent
                                radius: root.previewRadius
                                visible: preview.status !== Image.Ready && preview.status !== Image.Error
                            }

                            AnimatedPreviewImage {
                                id: preview

                                anchors.fill: parent
                                source: root.previewSource
                                animate: root.previewAnimated
                                cache: root.previewAnimated
                                visible: root.previewSource !== ""
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                                sourceSize.width: width
                                sourceSize.height: height
                                layer.enabled: true
                                layer.effect: MultiEffect {
                                    maskEnabled: true
                                    maskSource: previewMask
                                    maskThresholdMin: 0.5
                                    maskSpreadAtMin: 1
                                }
                            }
                        }

                        Item {
                            width: 1
                            height: preview.visible ? root.previewMarginBottom : 0
                        }

                        Column {
                            id: actionsSlot

                            width: parent.width
                        }

                        Column {
                            id: contentSlot

                            width: parent.width
                        }

                        Item {
                            id: loadingSlot

                            width: parent.width
                            visible: root.loading
                            height: visible ? sidebarLoading.height + root.loadingPadding * 2 : 0

                            LoadingIndicator {
                                id: sidebarLoading

                                objectName: "sidebarLoadingIndicator"
                                anchors.centerIn: parent
                                shown: root.loading
                            }
                        }
                    }
                }
            }

            SmoothWheelScroll {
                id: contentWheel

                flickable: scroller
            }

            AppScrollBar {
                anchors.top: scroller.top
                anchors.bottom: scroller.bottom
                anchors.right: scroller.right
                anchors.rightMargin: -root.contentPaddingX
                flickable: scroller
                visible: root.displayedHasContent
            }
        }

        Rectangle {
            id: footerArea

            objectName: "sidebarFooterArea"
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.leftMargin: root.shellPaddingX + root.contentPaddingX
            anchors.rightMargin: root.shellPaddingX + root.contentPaddingX
            height: footerSlot.height + root.footerPaddingY * 2
            visible: root.displayedHasContent
            opacity: swapItem.opacity
            color: "transparent"

            Column {
                id: footerSlot

                objectName: "sidebarFooter"
                y: root.footerPaddingY
                width: parent.width
            }
        }

        Rectangle {
            id: closeButton

            objectName: "sidebarCloseButton"
            x: panel.width - root.closeSize - root.closeInset
            y: root.closeInset
            width: root.closeSize
            height: root.closeSize
            radius: width / 2
            visible: root.displayedHasContent
            opacity: swapItem.opacity
            color: closeHover.hovered ? root.tokenColor("bgSurfaceHover", root.staticSurfaceHover) : root.topBarColor()

            Behavior on color {
                EasedColorAnimation { duration: Theme.durationBase }
            }

            Icon {
                anchors.centerIn: parent
                name: "close"
                size: root.closeIconSize
                color: root.tokenColor("text", root.staticText)
            }

            HoverHandler {
                id: closeHover
            }

            TapHandler {
                onTapped: root.clearRequested()
            }
        }
    }

    Rectangle {
        id: previewMask

        visible: false
        layer.enabled: true
        width: preview.width
        height: preview.height
        radius: root.previewRadius
        color: "white"
    }
}
