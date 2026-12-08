target("wpe-filter-qml-tests")
    set_kind("binary")
    add_rules("qt.console")
    add_files("tst_filter_main.cpp", { rules = "qt.moc" })
    add_includedirs(".", "../home")
    add_deps("wpe_core", { public = true })
    wpe_link_whole("wpe_features_filter", "wpe_layout", "wpe_features_wallpaper", "wpe_controls", "wpe_theme")
    add_frameworks("QtQuick", "QtQuickTest", "QtTest", "QtCore", "QtGui", "QtQml", "QtNetwork")
    add_tests("default", {
        runargs = { "-input", path.join(os.scriptdir(), "qml") },
        envs = { QT_QPA_PLATFORM = "offscreen" },
    })

target("filter_screenshot")
    set_kind("binary")
    add_rules("qt.console")
    add_files("filter_screenshot.cpp", { rules = "qt.moc" })
    add_includedirs(".", "../home")
    add_deps("wpe_core", { public = true })
    wpe_link_whole("wpe_features_filter", "wpe_layout", "wpe_features_wallpaper", "wpe_controls", "wpe_theme")
    add_frameworks("QtQuick", "QtTest", "QtCore", "QtGui", "QtQml", "QtNetwork")
