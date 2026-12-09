local FILTER_FEATURES = table.join(WPE_FEATURES.filter, WPE_FEATURES.layout, WPE_FEATURES.wallpaper, WPE_FEATURES.controls)

wpe_test({
    name = "filter-ui",
    files = { "tst_filter_main.cpp" },
    qml = true,
    features = FILTER_FEATURES,
    includes = { "../home" },
})

wpe_test({
    name = "filter-shot",
    kind = "tool",
    files = { "filter_screenshot.cpp" },
    features = FILTER_FEATURES,
    includes = { "../home" },
})
