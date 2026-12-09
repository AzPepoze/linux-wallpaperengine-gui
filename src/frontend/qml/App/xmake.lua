wpe_qml_module({
    name = "wpe_app_qml",
    uri = "Wpe.App",
    dir = os.scriptdir(),
    files = { "Main.qml", "ThemeSync.qml" },
    depends = { "QtQuick" },
    deps = {
        "wpe_app",
        "wpe_controls",
        "wpe_layout",
        "wpe_theme",
        "wpe_features_home",
        "wpe_features_logs",
        "wpe_features_settings",
        "wpe_features_wallpaper",
        "wpe_workshop",
        "wpe_features_display",
        "wpe_features_playlist",
        "wpe_features_filter",
        "wpe_features_sidebar",
    },
    frameworks = { "QtQuickControls2" },
})

target("linux-wallpaperengine-gui-qt")
    add_rules("qt.quickapp")
    add_files("../../src/main.cpp", { rules = "qt.moc" })
    add_deps("wpe_core", "wpe_app", "wpe_steam", { public = true })
    wpe_link_whole("wpe_app_qml", "wpe_layout", "wpe_controls", "wpe_theme", "wpe_preview", "wpe_features_home", "wpe_features_logs", "wpe_features_settings", "wpe_features_wallpaper", "wpe_workshop", "wpe_features_display", "wpe_features_playlist", "wpe_features_filter", "wpe_features_sidebar")
    add_frameworks("QtQuick", "QtQuickControls2", "QtGui", "QtQml", "QtNetwork")
    wpe_add_package_version()
