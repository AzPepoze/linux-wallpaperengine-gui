local SETTINGS_FEATURES = table.join(LWPE_GUI_FEATURES.settings, LWPE_GUI_FEATURES.controls)

lwpe_gui_test({
    name = "settings-ui",
    files = { "tst_main.cpp" },
    qml = true,
    qmldir = ".",
    features = SETTINGS_FEATURES,
    frameworks = { "QtQuickLayouts" },
})

lwpe_gui_test({
    name = "settings-shot",
    kind = "tool",
    files = { "preview/main.cpp" },
    features = SETTINGS_FEATURES,
    frameworks = { "QtQuickControls2", "QtQuickLayouts" },
    defines = {
        'LWPE_GUI_SETTINGS_PREVIEW_QML="' .. path.join(os.scriptdir(), "preview", "Preview.qml") .. '"',
        'LWPE_GUI_QML_IMPORT_DIR="' .. path.join(os.projectdir(), "build", "qml-import") .. '"',
    },
})
