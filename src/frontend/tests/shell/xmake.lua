lwpe_gui_test({
    name = "shell-ui",
    files = { "tst_main.cpp" },
    qml = true,
    qmldir = ".",
    features = table.join(LWPE_GUI_FEATURES.layout, LWPE_GUI_FEATURES.controls),
    frameworks = { "QtQuickControls2" },
})
