pragma Singleton

import QtQuick
import LwpeGui.Controls

QtObject {
    // ============================
    // State
    // ============================
    property ContextMenu contextMenu: null

    // ============================
    // Main logic
    // ============================
    function showContextMenu(x, y, items, title) {
        if (!contextMenu)
            return
        if (contextMenu.opened) {
            contextMenu.close()
            return
        }
        contextMenu.show(x, y, items, title)
    }
}
