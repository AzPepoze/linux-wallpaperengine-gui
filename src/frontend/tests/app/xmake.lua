local APP_FEATURES = {
    "wpe_app_qml", "wpe_layout", "wpe_controls", "wpe_theme", "wpe_features_home", "wpe_features_logs",
    "wpe_features_settings", "wpe_features_wallpaper", "wpe_workshop", "wpe_features_display",
    "wpe_features_playlist", "wpe_features_filter", "wpe_features_sidebar", "wpe_preview",
}

wpe_test({
    name = "app-unit",
    files = { "tst_app_wiring.cpp" },
    deps = { "wpe_app", "wpe_steam" },
    features = APP_FEATURES,
    includes = { "../home" },
    frameworks = { "QtQuickControls2" },
    version = true,
})
