local PLAYLIST_FEATURES = table.join(LWPE_GUI_FEATURES.playlist, LWPE_GUI_FEATURES.display, LWPE_GUI_FEATURES.wallpaper, LWPE_GUI_FEATURES.controls)

lwpe_gui_test({
    name = "playlist-ui",
    files = { "tst_playlist_main.cpp", "../display/qml_fixture.cpp" },
    headers = { "../display/qml_fixture.h", "../display/request_probe.h" },
    qml = true,
    features = PLAYLIST_FEATURES,
    includes = { "../display", "../home" },
})

lwpe_gui_test({
    name = "playlist-shot",
    kind = "tool",
    files = { "playlist_screenshot.cpp", "../display/qml_fixture.cpp" },
    headers = { "../display/qml_fixture.h", "../display/request_probe.h" },
    features = PLAYLIST_FEATURES,
    includes = { "../display", "../home" },
})
