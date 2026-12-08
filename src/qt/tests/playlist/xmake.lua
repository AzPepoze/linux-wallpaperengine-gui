target("wpe-playlist-qml-tests")
    set_kind("binary")
    add_rules("qt.console")
    add_files("tst_playlist_main.cpp", { rules = "qt.moc" })
    add_headerfiles("../display/qml_fixture.h", "../display/request_probe.h")
    add_includedirs("../display", "../home")
    add_deps("wpe_core", { public = true })
    wpe_link_whole("wpe_features_playlist", "wpe_features_display", "wpe_features_wallpaper", "wpe_controls", "wpe_theme")
    add_frameworks("QtQuick", "QtQuickTest", "QtTest", "QtCore", "QtGui", "QtQml", "QtNetwork")
    add_tests("default", {
        runargs = { "-input", path.join(os.scriptdir(), "qml") },
        envs = { QT_QPA_PLATFORM = "offscreen" },
    })

target("playlist_screenshot")
    set_kind("binary")
    add_rules("qt.console")
    add_files("playlist_screenshot.cpp", { rules = "qt.moc" })
    add_headerfiles("../display/qml_fixture.h", "../display/request_probe.h")
    add_includedirs("../display", "../home")
    add_deps("wpe_core", { public = true })
    wpe_link_whole("wpe_features_playlist", "wpe_features_display", "wpe_features_wallpaper", "wpe_controls", "wpe_theme")
    add_frameworks("QtQuick", "QtTest", "QtCore", "QtGui", "QtQml", "QtNetwork")
