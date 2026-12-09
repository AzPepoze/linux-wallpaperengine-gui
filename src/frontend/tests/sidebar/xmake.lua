for _, name in ipairs({ "tst_markup", "tst_sidebar_theme", "tst_sidebar_properties" }) do
    target(name)
        set_kind("binary")
        add_rules("qt.console")
        add_files(name .. ".cpp", { rules = "qt.moc" })
        add_includedirs(".", "../home")
        add_deps("wpe_core", { public = true })
        add_frameworks("QtTest", "QtCore", "QtGui", "QtQml", "QtNetwork")
        add_tests("default", { envs = { QT_QPA_PLATFORM = "offscreen" } })
end

target("wpe-sidebar-qml-tests")
    set_kind("binary")
    add_rules("qt.console")
    add_files("tst_sidebar_main.cpp", { rules = "qt.moc" })
    add_includedirs(".", "../home")
    add_deps("wpe_core", { public = true })
    wpe_link_whole("wpe_features_sidebar", "wpe_features_wallpaper", "wpe_controls", "wpe_theme")
    add_frameworks("QtQuick", "QtQuickTest", "QtTest", "QtCore", "QtGui", "QtQml", "QtNetwork")
    add_tests("default", {
        runargs = { "-input", path.join(os.scriptdir(), "qml") },
        envs = { QT_QPA_PLATFORM = "offscreen" },
    })

target("sidebar_screenshot")
    set_kind("binary")
    add_rules("qt.console")
    add_files("sidebar_screenshot.cpp", { rules = "qt.moc" })
    add_includedirs(".", "../home")
    add_deps("wpe_core", { public = true })
    wpe_link_whole("wpe_features_sidebar", "wpe_features_wallpaper", "wpe_controls", "wpe_theme")
    add_frameworks("QtQuick", "QtTest", "QtCore", "QtGui", "QtQml", "QtNetwork")
