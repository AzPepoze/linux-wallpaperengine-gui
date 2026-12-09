local LOGS_FEATURES = table.join(WPE_FEATURES.logs, WPE_FEATURES.controls)

wpe_test({
    name = "logs-unit",
    files = { "tst_log_model.cpp" },
})

wpe_test({
    name = "logs-ui",
    files = { "tst_main.cpp" },
    qml = true,
    qmldir = ".",
    features = LOGS_FEATURES,
})

wpe_test({
    name = "logs-shot",
    kind = "tool",
    files = { "logs_screenshot.cpp" },
    features = LOGS_FEATURES,
    frameworks = { "QtQuickControls2" },
    defines = {
        'WPE_QML_IMPORT_DIR="' .. path.join(os.projectdir(), "build", "qml-import") .. '"',
        'WPE_LOGS_SHOT_QML="' .. path.join(os.scriptdir(), "ShotWindow.qml") .. '"',
    },
})
