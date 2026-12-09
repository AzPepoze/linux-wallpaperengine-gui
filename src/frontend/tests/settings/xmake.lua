local SETTINGS_FEATURES = table.join(WPE_FEATURES.settings, WPE_FEATURES.controls)

wpe_test({
    name = "settings-ui",
    files = { "tst_main.cpp" },
    qml = true,
    qmldir = ".",
    features = SETTINGS_FEATURES,
    frameworks = { "QtQuickLayouts" },
})

wpe_test({
    name = "settings-shot",
    kind = "tool",
    files = { "preview/main.cpp" },
    features = SETTINGS_FEATURES,
    frameworks = { "QtQuickControls2", "QtQuickLayouts" },
    defines = {
        'WPE_SETTINGS_PREVIEW_QML="' .. path.join(os.scriptdir(), "preview", "Preview.qml") .. '"',
        'WPE_QML_IMPORT_DIR="' .. path.join(os.projectdir(), "build", "qml-import") .. '"',
    },
})
