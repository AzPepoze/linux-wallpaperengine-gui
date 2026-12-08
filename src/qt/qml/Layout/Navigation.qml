pragma Singleton

import QtQuick
import QtCore

QtObject {
    id: nav

    // ============================
    // Config
    // ============================
    readonly property var views: ["wallpapers", "workshop", "logs", "settings"]
    readonly property var featureNames: ({
        "wallpapers": "Home",
        "workshop": "Workshop",
        "logs": "Logs",
        "settings": "Settings"
    })
    readonly property int defaultSidebarWidth: 350
    readonly property int defaultFilterPanelWidth: 300

    // ============================
    // State
    // ============================
    property string activeView: "wallpapers"
    property bool sidebarHidden: true
    property bool showDisplayManager: false
    property bool showPlaylistManager: false
    property int sidebarWidth: defaultSidebarWidth
    property int filterPanelWidth: defaultFilterPanelWidth

    // Same keys as the localStorage entries in core/ui.ts
    readonly property Settings _store: Settings {
        id: store

        category: "Navigation"
    }

    // ============================
    // Helpers
    // ============================
    function isView(view) {
        return views.indexOf(view) >= 0
    }

    function viewSource(view) {
        const name = featureNames[view]
        return "qrc:/qt/qml/Wpe/Features/" + name + "/" + name + "View.qml"
    }

    // ============================
    // Main logic
    // ============================
    function setView(view) {
        if (isView(view))
            activeView = view
    }

    onSidebarWidthChanged: store.setValue("sidebarWidth", sidebarWidth)
    onFilterPanelWidthChanged: store.setValue("filterPanelWidth", filterPanelWidth)

    Component.onCompleted: {
        nav.sidebarWidth = store.value("sidebarWidth", nav.defaultSidebarWidth)
        nav.filterPanelWidth = store.value("filterPanelWidth", nav.defaultFilterPanelWidth)
    }
}
