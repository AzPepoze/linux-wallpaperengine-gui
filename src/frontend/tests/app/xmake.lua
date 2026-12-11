local APP_FEATURES = {
    "lwpe_gui_app_qml", "lwpe_gui_layout", "lwpe_gui_controls", "lwpe_gui_theme", "lwpe_gui_features_home", "lwpe_gui_features_logs",
    "lwpe_gui_features_settings", "lwpe_gui_features_wallpaper", "lwpe_gui_workshop", "lwpe_gui_features_display",
    "lwpe_gui_features_playlist", "lwpe_gui_features_filter", "lwpe_gui_features_sidebar", "lwpe_gui_preview",
}

lwpe_gui_test({
    name = "app-unit",
    files = { "tst_app_wiring.cpp" },
    deps = { "lwpe_gui_app", "lwpe_gui_steam" },
    features = APP_FEATURES,
    includes = { "../home" },
    frameworks = { "QtQuickControls2" },
    version = true,
})
