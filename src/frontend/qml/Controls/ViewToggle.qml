import QtQuick
import LwpeGui.Theme

SlidingCapsule {
    id: root

    // ============================
    // Config
    // ============================
    implicitHeight: Theme.toolbarControlHeight
    readonly property var viewOptions: [
        { id: "grid", label: Strings.t("ui.grid"), icon: "grid_view" },
        { id: "list", label: Strings.t("ui.list"), icon: "view_list" }
    ]

    // ============================
    // State
    // ============================
    property string viewMode: "grid"

    // ============================
    // Main logic
    // ============================
    options: root.viewOptions
    selectedId: root.viewMode === "grid" ? "grid" : "list"

    onChanged: (id) => {
        if (id === "grid")
            root.viewMode = "grid"
        else
            root.viewMode = root.viewMode === "detail" ? "detail" : "list"
    }
}
