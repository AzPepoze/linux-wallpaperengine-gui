import QtQuick
import Wpe.Controls
import Wpe.Theme

Item {
    id: root

    // ============================
    // Config
    // ============================
    property string view: ""
    property var inputs: ({})
    property string errorIcon: "error"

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

    Timer {
        id: unloadTimer

        onTriggered: root.unloadPending = false
    }

    function loadView() {
        if (!root.active)
            return
        unloadTimer.stop()
        root.unloadPending = false
        const props = Object.assign({}, root.inputs)
        // Deferred unload keeps the Settings outro alive long enough to finish.
        if (root.view === "settings")
            props.active = true
        loader.setSource(Navigation.viewSource(root.view), props)
    }

    function unloadView() {
        if (root.view !== "settings" || loader.item === null)
            return
        loader.item.active = false
        unloadTimer.interval = loader.item.transitionDuration
        root.unloadPending = true
        unloadTimer.restart()
    }

    onActiveChanged: root.active ? root.loadView() : root.unloadView()
    Component.onCompleted: root.loadView()

    EmptyState {
        anchors.centerIn: parent
        visible: root.failed
        icon: root.errorIcon
        title: Strings.t(Navigation.titleKey(root.view))
    }
}
