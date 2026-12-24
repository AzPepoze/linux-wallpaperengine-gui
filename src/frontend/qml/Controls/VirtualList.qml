import QtQuick
import LwpeGui.Theme

Item {
    id: root

    // ============================
    // Config
    // ============================
    property var model
    property Component delegate
    property real itemHeight: 56
    property real gap: 8
    property real padding: 20
    property real headerSpace: 0
    property bool reuseItems: true
    property bool transitionEnabled: false
    property bool expectEnter: false
    property bool viewSwitchEnabled: false
    readonly property int viewSwitchOffset: Theme.viewSwitchFlyOffset
    readonly property real viewSwitchSpinnerThreshold: 0.01
    readonly property int viewSwitchDuration: Theme.durationViewSwitch
    readonly property int viewSwitchEnterDelay: Theme.delayViewSwitchEnter
    readonly property real cellHeight: root.itemHeight + root.gap
    readonly property int transitionDuration: Theme.durationSlow
    readonly property int topScrollMs: 400
    readonly property int transitionStaggerSlots: 10
    readonly property int transitionStaggerStep: Theme.performanceMode ? 0 : 20
    readonly property real transitionExitScale: 0.95

    // ============================
    // State
    // ============================
    property string _phase: "idle"
    property bool _dataReady: false
    property bool _enterHasItems: false
    property var _enterItems: []
    readonly property bool transitioning: root._phase !== "idle"
    property string loadingText: ""
    readonly property bool awaitingData: root._phase === "waiting"
    readonly property bool enterPending: root.transitionEnabled && (root.expectEnter || root._phase === "waiting" || root._phase === "entering")
    property string _viewPhase: "idle"
    readonly property bool viewSwitching: root._viewPhase !== "idle"
    property real _previousHeaderSpace: 0
    property real scrolled: 0
    property bool _adjusting: false

    signal exitFinished()
    signal viewExitFinished()
    signal viewEnterFinished()

    // ============================
    // Helpers
    // ============================
    // A header that grows or shrinks keeps the library where it was, unless the header was on screen.
    onHeaderSpaceChanged: {
        const remembered = root.scrolled;
        const oldSpace = root._previousHeaderSpace;
        root._previousHeaderSpace = root.headerSpace;
        root._adjusting = true;
        root.list.topMargin = root.padding + root.headerSpace;
        if (remembered <= oldSpace) {
            const minY = root.list.originY - root.list.topMargin;
            const maxY = Math.max(minY, root.list.originY + root.list.contentHeight + root.list.bottomMargin - root.list.height);
            root.list.contentY = Math.min(Math.max(minY + remembered, minY), maxY);
        }
        root._adjusting = false;
        root._updateScrolled();
    }

    function _updateScrolled() {
        if (root._adjusting)
            return;
        root.scrolled = root.list.contentY - root.list.originY + root.list.topMargin;
    }

    function scrollToTop() {
        topScrollAnimation.to = root.list.originY - root.list.topMargin;
        topScrollAnimation.restart();
    }

    function forwardWheel(event) {
        wheelScroll.handleWheel(event);
    }

    function _liveDelegates() {
        const items = [];
        const children = root.list.contentItem.children;
        for (let i = 0; i < children.length; i++) {
            const item = children[i];
            if (item.width > 0 && item.height > 0)
                items.push(item);
        }
        items.sort((a, b) => a.y !== b.y ? a.y - b.y : a.x - b.x);
        return items;
    }

    function _staggerDelay(item, position) {
        const index = typeof item.index === "number" ? item.index : position;
        return (index % root.transitionStaggerSlots) * root.transitionStaggerStep;
    }

    function beginExit() {
        if (!root.transitionEnabled || root._phase === "exiting" || root._phase === "waiting")
            return;
        root._dataReady = false;
        const items = root.transitionDuration === 0 ? [] : root._liveDelegates();
        if (items.length === 0) {
            root._phase = "waiting";
            Qt.callLater(root._emitExitFinished);
            return;
        }
        root._phase = "exiting";
        let maxDelay = 0;
        for (let i = 0; i < items.length; i++) {
            const delay = root._staggerDelay(items[i], i);
            maxDelay = Math.max(maxDelay, delay);
            const anim = exitAnimationComponent.createObject(root, {delegateItem: items[i], delayMs: delay, durationMs: root.transitionDuration, exitScale: root.transitionExitScale});
            if (anim !== null)
                anim.start();
        }
        _exitTimer.interval = root.transitionDuration + maxDelay;
        _exitTimer.restart();
    }

    function _emitExitFinished() {
        root.exitFinished();
    }

    function _finishExit() {
        if (root._phase !== "exiting")
            return;
        root._phase = "waiting";
        root.exitFinished();
        if (root._dataReady)
            root._beginEnter();
    }

    function _startEnterItem(item, position) {
        if (root._enterItems.indexOf(item) >= 0)
            return;
        root._enterItems.push(item);
        root._enterHasItems = true;
        if (root.transitionDuration === 0) {
            item.opacity = 1;
            item.scale = 1;
            return;
        }
        const anim = enterAnimationComponent.createObject(root, {delegateItem: item, delayMs: root._staggerDelay(item, position), durationMs: root.transitionDuration, startScale: root.transitionExitScale});
        if (anim !== null)
            anim.start();
    }

    function _enterLiveDelegates() {
        const items = root._liveDelegates();
        for (let i = 0; i < items.length; i++)
            root._startEnterItem(items[i], i);
    }

    function _beginEnter() {
        root._phase = "entering";
        root._enterItems = [];
        root._enterHasItems = false;
        root._enterLiveDelegates();
        _enterTimer.restart();
    }

    function _finishEnter() {
        if (root._phase !== "entering")
            return;
        root._phase = "idle";
        root._dataReady = false;
        root._enterItems = [];
    }

    // Electron fly: container opacity + x offset, OutCubic (Svelte cubicOut).
    function beginViewExit() {
        if (!root.viewSwitchEnabled) {
            Qt.callLater(root._emitViewExitFinished);
            return;
        }
        if (root._viewPhase === "exiting")
            return;
        root._viewPhase = "exiting";
        _viewEnterDelayTimer.stop();
        _viewFlyIn.stop();
        if (root.viewSwitchDuration === 0) {
            flyLayer.opacity = 0;
            flyLayer.x = root.viewSwitchOffset;
            Qt.callLater(root._finishViewExit);
            return;
        }
        _viewFlyOut.start();
    }

    function _finishViewExit() {
        if (root._viewPhase !== "exiting")
            return;
        root._viewPhase = "waiting";
        root.viewExitFinished();
    }

    function _emitViewExitFinished() {
        root.viewExitFinished();
    }

    function beginViewEnter() {
        if (!root.viewSwitchEnabled) {
            flyLayer.opacity = 1;
            flyLayer.x = 0;
            Qt.callLater(root._emitViewEnterFinished);
            return;
        }
        if (root._viewPhase === "entering")
            return;
        root._viewPhase = "entering";
        _viewFlyOut.stop();
        flyLayer.opacity = 0;
        flyLayer.x = root.viewSwitchOffset;
        _viewEnterDelayTimer.interval = root.viewSwitchEnterDelay;
        _viewEnterDelayTimer.restart();
    }

    function _finishViewEnter() {
        if (root._viewPhase !== "entering")
            return;
        root._viewPhase = "idle";
        root.viewEnterFinished();
    }

    function _emitViewEnterFinished() {
        root.viewEnterFinished();
    }

    // ============================
    // Main logic
    // ============================
    readonly property alias list: list

    NumberAnimation {
        id: topScrollAnimation

        target: root.list
        property: "contentY"
        duration: Theme.duration(root.topScrollMs)
        easing.type: Easing.BezierSpline
        easing.bezierCurve: Theme.bezierCurve
    }

    implicitWidth: 320
    implicitHeight: root.cellHeight

    Connections {
        target: root.model

        function onModelReset() {
            if (!root.transitionEnabled)
                return;
            if (root._phase === "waiting")
                root._beginEnter();
            else if (root._phase === "exiting")
                root._dataReady = true;
            else if (root.expectEnter)
                root._beginEnter();
        }
    }

    Timer {
        id: _exitTimer

        repeat: false
        onTriggered: root._finishExit()
    }

    Timer {
        id: _enterTimer

        repeat: false
        interval: root.transitionDuration + (root.transitionStaggerSlots - 1) * root.transitionStaggerStep
        onTriggered: root._finishEnter()
    }

    // The add transition does not run for delegates recycled by a model reset, so catch delegates created or recycled after the enter phase starts.
    FrameAnimation {
        running: root._phase === "entering"
        onTriggered: root._enterLiveDelegates()
    }

    Component {
        id: exitAnimationComponent

        ParallelAnimation {
            id: exitAnimation

            property var delegateItem: null
            property int delayMs: 0
            property int durationMs: 0
            property real exitScale: 1

            SequentialAnimation {
                PauseAnimation {
                    duration: exitAnimation.delayMs
                }
                EasedAnimation {
                    target: exitAnimation.delegateItem
                    property: "opacity"
                    to: 0
                    duration: exitAnimation.durationMs
                }
            }
            SequentialAnimation {
                PauseAnimation {
                    duration: exitAnimation.delayMs
                }
                EasedAnimation {
                    target: exitAnimation.delegateItem
                    property: "scale"
                    to: exitAnimation.exitScale
                    duration: exitAnimation.durationMs
                }
            }
            onStopped: exitAnimation.destroy()
        }
    }

    Component {
        id: enterAnimationComponent

        ParallelAnimation {
            id: enterAnimation

            property var delegateItem: null
            property int delayMs: 0
            property int durationMs: 0
            property real startScale: 1

            SequentialAnimation {
                PauseAnimation {
                    duration: enterAnimation.delayMs
                }
                EasedAnimation {
                    target: enterAnimation.delegateItem
                    property: "opacity"
                    from: 0
                    to: 1
                    duration: enterAnimation.durationMs
                }
            }
            SequentialAnimation {
                PauseAnimation {
                    duration: enterAnimation.delayMs
                }
                EasedAnimation {
                    target: enterAnimation.delegateItem
                    property: "scale"
                    from: enterAnimation.startScale
                    to: 1
                    duration: enterAnimation.durationMs
                }
            }
            onStopped: enterAnimation.destroy()
        }
    }

    Component.onCompleted: {
        root.list.topMargin = root.padding + root.headerSpace;
        root._updateScrolled();
        if (root.viewSwitchEnabled) {
            root._viewPhase = "waiting";
            flyLayer.opacity = 0;
            flyLayer.x = root.viewSwitchOffset;
        }
    }

    Timer {
        id: _viewEnterDelayTimer

        repeat: false
        onTriggered: _viewFlyIn.start()
    }

    ParallelAnimation {
        id: _viewFlyOut

        NumberAnimation {
            target: flyLayer
            property: "opacity"
            to: 0
            duration: root.viewSwitchDuration
            easing.type: Easing.OutCubic
        }
        NumberAnimation {
            target: flyLayer
            property: "x"
            to: root.viewSwitchOffset
            duration: root.viewSwitchDuration
            easing.type: Easing.OutCubic
        }
        onStopped: root._finishViewExit()
    }

    ParallelAnimation {
        id: _viewFlyIn

        NumberAnimation {
            target: flyLayer
            property: "opacity"
            to: 1
            duration: root.viewSwitchDuration
            easing.type: Easing.OutCubic
        }
        NumberAnimation {
            target: flyLayer
            property: "x"
            to: 0
            duration: root.viewSwitchDuration
            easing.type: Easing.OutCubic
        }
        onStopped: root._finishViewEnter()
    }

    Item {
        id: flyLayer

        anchors.fill: parent

    ListView {
        id: list

        anchors.fill: parent
        spacing: root.gap
        topMargin: root.padding
        bottomMargin: root.padding
        leftMargin: root.padding
        rightMargin: root.padding
        cacheBuffer: root.cellHeight * 2
        reuseItems: root.reuseItems
        clip: true
        model: root.model
        delegate: root.delegate
        boundsBehavior: Flickable.StopAtBounds
        onContentYChanged: root._updateScrolled()
        onMovementStarted: topScrollAnimation.stop()
        onOriginYChanged: root._updateScrolled()
        onTopMarginChanged: root._updateScrolled()

    }

    SmoothWheelScroll {
        id: wheelScroll

        flickable: list
        onScrollStarted: topScrollAnimation.stop()
    }

    AppScrollBar {
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.right: parent.right
        flickable: list
    }

    }

    LoadingIndicator {
        objectName: "transitionSpinner"

        anchors.centerIn: parent
        text: root.loadingText
        shown: root.awaitingData || (root._phase === "entering" && !root._enterHasItems) || root._viewPhase === "waiting" || ((root._viewPhase === "entering" || root._viewPhase === "exiting") && flyLayer.opacity < root.viewSwitchSpinnerThreshold)
    }
}
