lwpe_gui_test({
    name = "home-unit",
    files = { "tst_filter_model.cpp", "tst_playlist_model.cpp", "tst_screen_model.cpp" },
    features = table.join(LWPE_GUI_FEATURES.home, LWPE_GUI_FEATURES.wallpaper, LWPE_GUI_FEATURES.display,
        LWPE_GUI_FEATURES.playlist, LWPE_GUI_FEATURES.filter, LWPE_GUI_FEATURES.controls),
})
