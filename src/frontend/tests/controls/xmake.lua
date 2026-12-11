lwpe_gui_test({
    name = "controls-ui",
    files = { "tst_main.cpp" },
    qml = true,
    qmldir = ".",
    features = LWPE_GUI_FEATURES.controls,
})
