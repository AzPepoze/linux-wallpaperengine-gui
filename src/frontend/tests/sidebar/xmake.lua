local SIDEBAR_FEATURES = table.join(WPE_FEATURES.sidebar, WPE_FEATURES.wallpaper, WPE_FEATURES.controls, WPE_FEATURES.layout)

wpe_test({
    name = "sidebar-unit",
    files = { "tst_markup.cpp", "tst_sidebar_theme.cpp", "tst_sidebar_properties.cpp" },
    includes = { "../home" },
})

wpe_test({
    name = "sidebar-ui",
    files = { "tst_sidebar_main.cpp" },
    qml = true,
    features = SIDEBAR_FEATURES,
    includes = { "../home" },
})

wpe_test({
    name = "sidebar-shot",
    kind = "tool",
    files = { "sidebar_screenshot.cpp" },
    features = SIDEBAR_FEATURES,
    includes = { "../home" },
})
