import QtQuick
import "EngineOptions.js" as EngineOptions

EngineGroups {
    id: root

    // ============================
    // Config
    // ============================

    required property var optionGroups
    required property var settingGroups

    // ============================
    // Main logic
    // ============================

    groups: EngineOptions.pageGroups(root.optionGroups, root.settingGroups, "engine")
}
