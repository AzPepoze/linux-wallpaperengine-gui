import QtQuick
import Wpe.Theme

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
    property bool reuseItems: true
    property bool transitionEnabled: false
    readonly property real cellHeight: root.itemHeight + root.gap
    readonly property int transitionDuration: Theme.durationSlow
    readonly property int transitionStaggerSlots: 10
    readonly property int transitionStaggerStep: Theme.performanceMode ? 0 : 20
    readonly property real transitionExitScale: 0.95

    // ============================
    // State
    // ============================
    property string _phase: "idle"
    property bool _dataReady: false
    readonly property bool transitioning: root._phase !== "idle"
    readonly property bool awaitingData: root._phase === "waiting"

    signal exitFinished()

    // ============================
    // Helpers
    // ============================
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

    function _beginEnter() {
        root._phase = "entering";
        _enterTimer.restart();
    }

    function _finishEnter() {
        root._phase = "idle";
        root._dataReady = false;
        for (const item of root._liveDelegates()) {
            item.opacity = 1;
            item.scale = 1;
        }
    }

    // ============================
    // Main logic
    // ============================
    readonly property alias list: list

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

        add: Transition {
            enabled: root.transitionEnabled && (root._phase === "waiting" || root._phase === "entering")

            ParallelAnimation {
                EasedAnimation {
                    property: "opacity"
                    from: 0
                    to: 1
                    duration: root.transitionDuration
                }
                EasedAnimation {
                    property: "scale"
                    from: root.transitionExitScale
                    to: 1
                    duration: root.transitionDuration
                }
            }
        }
    }

    SmoothWheelScroll {
        flickable: list
    }

    AppScrollBar {
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.right: parent.right
        flickable: list
    }

    Spinner {
        objectName: "transitionSpinner"

        anchors.centerIn: parent
        visible: root.awaitingData
    }
}
