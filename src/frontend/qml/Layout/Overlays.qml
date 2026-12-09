pragma Singleton

import QtQuick
import Wpe.Controls

QtObject {
    // ============================
    // State
    // ============================
    property ContextMenu contextMenu: null

    // ============================
    // Main logic
    // ============================
    function showContextMenu(x, y, items, title) {
        if (contextMenu)
            contextMenu.show(x, y, items, title)
    }
}
