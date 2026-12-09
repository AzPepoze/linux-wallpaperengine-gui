pragma Singleton

import QtQuick

QtObject {
    id: manager

    // ============================
    // Config
    // ============================
    signal showRequested(string message, string type)

    // ============================
    // Main logic
    // ============================
    function show(message, type = "success") {
        manager.showRequested(message, type)
    }
}
