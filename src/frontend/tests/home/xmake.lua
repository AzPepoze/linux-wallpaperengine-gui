local HOME_FEATURES = table.join(LWPE_GUI_FEATURES.home, LWPE_GUI_FEATURES.wallpaper, LWPE_GUI_FEATURES.sidebar,
    LWPE_GUI_FEATURES.display, LWPE_GUI_FEATURES.playlist, LWPE_GUI_FEATURES.filter, LWPE_GUI_FEATURES.layout, LWPE_GUI_FEATURES.controls)

lwpe_gui_test({
    name = "home-unit",
    files = { "tst_filter_model.cpp", "tst_playlist_model.cpp", "tst_screen_model.cpp", "tst_thumbnail_preview.cpp", "tst_preview_grid.cpp" },
    features = HOME_FEATURES,
})

lwpe_gui_test({
    name = "home-ui",
    files = { "tst_home_main.cpp" },
    qml = true,
    features = HOME_FEATURES,
})

lwpe_gui_test({
    name = "home-shot",
    kind = "tool",
    files = { "home_screenshot.cpp" },
    features = table.join(LWPE_GUI_FEATURES.home, LWPE_GUI_FEATURES.wallpaper, LWPE_GUI_FEATURES.sidebar, LWPE_GUI_FEATURES.layout, LWPE_GUI_FEATURES.controls),
})
