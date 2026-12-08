for _, name in ipairs({ "tst_filter_model", "tst_playlist_model", "tst_screen_model" }) do
    target(name)
        set_kind("binary")
        add_rules("qt.console")
        add_files(name .. ".cpp", { rules = "qt.moc" })
        add_includedirs(".")
        add_deps("wpe_core", { public = true })
        add_frameworks("QtTest", "QtCore", "QtGui", "QtQml", "QtNetwork")
        add_tests("default", { envs = { QT_QPA_PLATFORM = "offscreen" } })
end

target("wpe-home-qml-tests")
    set_kind("binary")
    add_rules("qt.console")
    add_files("tst_home_main.cpp", { rules = "qt.moc" })
    add_includedirs(".")
    add_deps("wpe_core", { public = true })
    wpe_link_whole("wpe_features_home", "wpe_features_wallpaper", "wpe_features_sidebar", "wpe_features_display", "wpe_features_playlist", "wpe_features_filter", "wpe_layout", "wpe_controls", "wpe_theme")
    add_frameworks("QtQuick", "QtQuickTest", "QtTest", "QtCore", "QtGui", "QtQml", "QtNetwork")
    add_tests("default", {
        runargs = { "-input", path.join(os.scriptdir(), "qml") },
        envs = { QT_QPA_PLATFORM = "offscreen" },
    })

target("home_screenshot")
    set_kind("binary")
    add_rules("qt.console")
    add_files("home_screenshot.cpp", { rules = "qt.moc" })
    add_includedirs(".")
    add_deps("wpe_core", { public = true })
    wpe_link_whole("wpe_features_home", "wpe_features_wallpaper", "wpe_features_sidebar", "wpe_layout", "wpe_controls", "wpe_theme")
    add_frameworks("QtQuick", "QtTest", "QtCore", "QtGui", "QtQml", "QtNetwork")

target("tst_thumbnail_preview")
    set_kind("binary")
    add_rules("qt.console")
    add_files("tst_thumbnail_preview.cpp", { rules = "qt.moc" })
    add_includedirs(".")
    add_deps("wpe_core", { public = true })
    wpe_link_whole("wpe_features_home", "wpe_features_wallpaper", "wpe_features_sidebar", "wpe_features_display", "wpe_features_playlist", "wpe_features_filter", "wpe_layout", "wpe_controls", "wpe_theme")
    add_frameworks("QtQuick", "QtTest", "QtCore", "QtGui", "QtQml", "QtNetwork")
    add_tests("default", {
        envs = { QT_QPA_PLATFORM = "offscreen" },
    })
