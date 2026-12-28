import QtQuick
import "EngineOptions.js" as EngineOptions

Column {
    id: root

    // ============================
    // Config
    // ============================

    required property var engineSettings
    required property var tr
    required property var optionGroups

    // ============================
    // Main logic
    // ============================

    width: parent ? parent.width : 0
    spacing: 16

    EngineOptionRows {
        settings: root.engineSettings
        tr: root.tr
        rows: EngineOptions.rowsFor(root.optionGroups, "interaction", "")
    }
}
