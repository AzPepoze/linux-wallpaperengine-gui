local FILTER_FEATURES = table.join(LWPE_GUI_FEATURES.filter, LWPE_GUI_FEATURES.layout, LWPE_GUI_FEATURES.wallpaper, LWPE_GUI_FEATURES.controls)

lwpe_gui_test({
    name = "filter-ui",
    files = { "tst_filter_main.cpp" },
    qml = true,
    features = FILTER_FEATURES,
    includes = { "../home" },
})

lwpe_gui_test({
    name = "filter-shot",
    kind = "tool",
    files = { "filter_screenshot.cpp" },
    features = FILTER_FEATURES,
    includes = { "../home" },
})
