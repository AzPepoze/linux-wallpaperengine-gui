import QtQuick
import LwpeGui.Controls
import LwpeGui.Theme

Item {
    id: root

    // ============================
    // Config
    // ============================
    property string view: ""
    property var inputs: ({})
    property string errorIcon: "error"

    readonly property int enterDelayMs: 200
    readonly property int durationMs: 200
    readonly property real hiddenScale: 0.99

    transformOrigin: Item.Center

    // ============================
    // Helpers
    // ============================
    readonly property bool active: Navigation.activeView === root.view
    readonly property bool failed: loader.status === Loader.Error
    readonly property var item: loader.item
    property bool unloadPending: false

    // ============================
    // Main logic
    // ============================
    Loader {
        id: loader

        anchors.fill: parent
        active: root.active || root.unloadPending
        visible: !root.failed
    }

    SequentialAnimation {
        id: enterAnimation

        PauseAnimation {
            duration: Theme.duration(root.enterDelayMs)
        }

        ParallelAnimation {
            NumberAnimation {
                target: root
                property: "opacity"
                from: 0
                to: 1
                duration: Theme.duration(root.durationMs)
                easing.type: Easing.OutCubic
            }
            NumberAnimation {
                target: root
                property: "scale"
                from: root.hiddenScale
                to: 1
                duration: Theme.duration(root.durationMs)
                easing.type: Easing.OutCubic
            }
        }
    }

    ParallelAnimation {
        id: exitAnimation

        NumberAnimation {
            target: root
            property: "opacity"
            to: 0
            duration: Theme.duration(root.durationMs)
            easing.type: Easing.OutCubic
        }
        NumberAnimation {
            target: root
            property: "scale"
            to: root.hiddenScale
            duration: Theme.duration(root.durationMs)
            easing.type: Easing.OutCubic
        }

        onFinished: root.unloadPending = false
    }

    function loadView() {
        if (!root.active)
            return
        enterAnimation.stop()
        exitAnimation.stop()
        root.unloadPending = false
        root.opacity = 0
        root.scale = root.hiddenScale
        const props = Object.assign({}, root.inputs)
        loader.setSource(Navigation.viewSource(root.view), props)
        enterAnimation.restart()
    }

    function unloadView() {
        if (loader.item === null)
            return
        enterAnimation.stop()
        root.unloadPending = true
        exitAnimation.restart()
    }

    onActiveChanged: root.active ? root.loadView() : root.unloadView()
    Component.onCompleted: root.loadView()

    StatusState {
        anchors.centerIn: parent
        visible: root.failed
        severity: "error"
        icon: root.errorIcon
        title: Strings.t(Navigation.titleKey(root.view))
    }
}
