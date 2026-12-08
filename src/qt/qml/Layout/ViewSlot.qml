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

    // ============================
    // Main logic
    // ============================
    Loader {
        id: loader

        anchors.fill: parent
        active: root.active
        visible: !root.failed
    }

    function loadView() {
        if (root.active)
            loader.setSource(Navigation.viewSource(root.view), root.inputs)
    }

    onActiveChanged: root.loadView()
    Component.onCompleted: root.loadView()

    EmptyState {
        anchors.centerIn: parent
        visible: root.failed
        icon: root.errorIcon
        title: Strings.t(Navigation.titleKey(root.view))
    }
}
