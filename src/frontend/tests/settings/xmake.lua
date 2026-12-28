lwpe_gui_test({
    name = "settings-unit",
    files = { "tst_engine_options.cpp" },
    features = LWPE_GUI_FEATURES.settings,
    frameworks = { "QtQuickLayouts" },
})
