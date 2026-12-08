target("linux-wallpaperengine-gui-qt")
    add_rules("qt.quickapp")
    add_files("../../src/main.cpp", { rules = "qt.moc" })
    add_deps("wpe_core", "wpe_locales", { public = true })
    wpe_link_whole("wpe_layout", "wpe_controls", "wpe_theme")
    add_frameworks("QtQuick", "QtQuickControls2", "QtGui", "QtQml", "QtNetwork")
    wpe_qml_add_module({
        uri = "Wpe.App",
        dir = os.scriptdir(),
        files = { "Main.qml", "ThemeSync.qml" },
        depends = { "QtQuick" },
    })
