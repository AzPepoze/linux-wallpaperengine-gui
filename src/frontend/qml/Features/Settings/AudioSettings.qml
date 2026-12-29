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
    required property var settingGroups
    readonly property var audioRows: EngineOptions.pageRows(root.optionGroups, root.settingGroups, "audio")

    // ============================
    // Main logic
    // ============================

    width: parent ? parent.width : 0
    spacing: 16

    EngineOptionRows {
        settings: root.engineSettings
        tr: root.tr
        rows: EngineOptions.rowsNamed(root.audioRows, ["--silent"])
    }

    SlideReveal {
        shown: root.engineSettings.value("--silent") !== true

        EngineOptionRows {
            settings: root.engineSettings
            tr: root.tr
            rows: EngineOptions.rowsExcept(root.audioRows, ["--silent"])
        }
    }
}
