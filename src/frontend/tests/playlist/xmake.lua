local PLAYLIST_FEATURES = table.join(WPE_FEATURES.playlist, WPE_FEATURES.display, WPE_FEATURES.wallpaper, WPE_FEATURES.controls)

wpe_test({
    name = "playlist-ui",
    files = { "tst_playlist_main.cpp", "../display/qml_fixture.cpp" },
    headers = { "../display/qml_fixture.h", "../display/request_probe.h" },
    qml = true,
    features = PLAYLIST_FEATURES,
    includes = { "../display", "../home" },
})

wpe_test({
    name = "playlist-shot",
    kind = "tool",
    files = { "playlist_screenshot.cpp", "../display/qml_fixture.cpp" },
    headers = { "../display/qml_fixture.h", "../display/request_probe.h" },
    features = PLAYLIST_FEATURES,
    includes = { "../display", "../home" },
})
