local SIDEBAR_FEATURES = table.join(LWPE_GUI_FEATURES.sidebar, LWPE_GUI_FEATURES.wallpaper, LWPE_GUI_FEATURES.controls, LWPE_GUI_FEATURES.layout)

lwpe_gui_test({
    name = "sidebar-unit",
    files = { "tst_markup.cpp", "tst_sidebar_theme.cpp", "tst_sidebar_properties.cpp" },
    includes = { "../home" },
})

lwpe_gui_test({
    name = "sidebar-ui",
    files = { "tst_sidebar_main.cpp" },
    qml = true,
    features = SIDEBAR_FEATURES,
    includes = { "../home" },
})

lwpe_gui_test({
    name = "sidebar-shot",
    kind = "tool",
    files = { "sidebar_screenshot.cpp" },
    features = SIDEBAR_FEATURES,
    includes = { "../home" },
})
