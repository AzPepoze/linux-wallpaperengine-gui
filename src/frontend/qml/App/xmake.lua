lwpe_gui_qml_module({
    name = "lwpe_gui_app_qml",
    uri = "LwpeGui.App",
    dir = os.scriptdir(),
    files = { "Main.qml", "ThemeSync.qml" },
    depends = { "QtQuick" },
    deps = {
        "lwpe_gui_app",
        "lwpe_gui_controls",
        "lwpe_gui_layout",
        "lwpe_gui_theme",
        "lwpe_gui_features_home",
        "lwpe_gui_features_logs",
        "lwpe_gui_features_settings",
        "lwpe_gui_features_wallpaper",
        "lwpe_gui_workshop",
        "lwpe_gui_features_display",
        "lwpe_gui_features_playlist",
        "lwpe_gui_features_filter",
        "lwpe_gui_features_sidebar",
    },
    frameworks = { "QtQuickControls2" },
})

target("linux-wallpaperengine-gui-qt")
    add_rules("qt.quickapp")
    add_files("../../src/main.cpp", { rules = "qt.moc" })
    add_deps("lwpe_gui_core", "lwpe_gui_app", "lwpe_gui_steam", { public = true })
    lwpe_gui_link_whole("lwpe_gui_app_qml", "lwpe_gui_layout", "lwpe_gui_controls", "lwpe_gui_theme", "lwpe_gui_preview", "lwpe_gui_features_home", "lwpe_gui_features_logs", "lwpe_gui_features_settings", "lwpe_gui_features_wallpaper", "lwpe_gui_workshop", "lwpe_gui_features_display", "lwpe_gui_features_playlist", "lwpe_gui_features_filter", "lwpe_gui_features_sidebar")
    add_frameworks("QtQuick", "QtQuickControls2", "QtGui", "QtQml", "QtNetwork")
    lwpe_gui_add_package_version()
    lwpe_gui_qrc_add({ name = "app_icons", prefix = "/icons", base = path.join(os.projectdir(), "packaging", "shared", "assets"), files = { "io.github.AzPepoze.linux-wallpaperengine-gui.png" } })
