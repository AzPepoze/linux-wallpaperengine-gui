import QtQuick
import Wpe.Controls
import Wpe.Theme

Item {
    id: root

    // ============================
    // Config
    // ============================
    property string view: ""
    property string errorIcon: "error"

    // ============================
    // Helpers
    // ============================
    readonly property bool active: Navigation.activeView === root.view
    readonly property bool failed: loader.status === Loader.Error

    // ============================
    // Main logic
    // ============================
    Loader {
        id: loader

        anchors.fill: parent
        active: root.active
        source: root.active ? Navigation.viewSource(root.view) : ""
        visible: !root.failed
    }

    EmptyState {
        anchors.centerIn: parent
        visible: root.failed
        icon: root.errorIcon
        title: Strings.t("topbar." + root.view)
    }
}
