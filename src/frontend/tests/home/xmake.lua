local HOME_FEATURES = table.join(WPE_FEATURES.home, WPE_FEATURES.wallpaper, WPE_FEATURES.sidebar,
    WPE_FEATURES.display, WPE_FEATURES.playlist, WPE_FEATURES.filter, WPE_FEATURES.layout, WPE_FEATURES.controls)

wpe_test({
    name = "home-unit",
    files = { "tst_filter_model.cpp", "tst_playlist_model.cpp", "tst_screen_model.cpp", "tst_thumbnail_preview.cpp", "tst_preview_grid.cpp" },
    features = HOME_FEATURES,
})

wpe_test({
    name = "home-ui",
    files = { "tst_home_main.cpp" },
    qml = true,
    features = HOME_FEATURES,
})

wpe_test({
    name = "home-shot",
    kind = "tool",
    files = { "home_screenshot.cpp" },
    features = table.join(WPE_FEATURES.home, WPE_FEATURES.wallpaper, WPE_FEATURES.sidebar, WPE_FEATURES.layout, WPE_FEATURES.controls),
})
