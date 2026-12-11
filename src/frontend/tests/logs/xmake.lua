local LOGS_FEATURES = table.join(LWPE_GUI_FEATURES.logs, LWPE_GUI_FEATURES.controls)

lwpe_gui_test({
    name = "logs-unit",
    files = { "tst_log_model.cpp" },
})

lwpe_gui_test({
    name = "logs-ui",
    files = { "tst_main.cpp" },
    qml = true,
    qmldir = ".",
    features = LOGS_FEATURES,
})

lwpe_gui_test({
    name = "logs-shot",
    kind = "tool",
    files = { "logs_screenshot.cpp" },
    features = LOGS_FEATURES,
    frameworks = { "QtQuickControls2" },
    defines = {
        'LWPE_GUI_QML_IMPORT_DIR="' .. path.join(os.projectdir(), "build", "qml-import") .. '"',
        'LWPE_GUI_LOGS_SHOT_QML="' .. path.join(os.scriptdir(), "ShotWindow.qml") .. '"',
    },
})
