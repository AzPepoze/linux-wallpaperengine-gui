local PROBE_FEATURES = {
    "wpe_app_qml", "wpe_layout", "wpe_controls", "wpe_theme", "wpe_features_home", "wpe_features_logs",
    "wpe_features_settings", "wpe_features_wallpaper", "wpe_workshop", "wpe_features_display",
    "wpe_features_playlist", "wpe_features_filter", "wpe_features_sidebar", "wpe_preview",
}

wpe_test({
    name = "app-probe",
    kind = "tool",
    files = { "probe_main.cpp" },
    deps = { "wpe_app", "wpe_steam" },
    features = PROBE_FEATURES,
    includes = { "../home" },
    frameworks = { "QtQuickControls2" },
    version = true,
    defines = { 'WPE_PROBE_FIXTURE_DIR="' .. path.join(os.scriptdir(), "fixtures") .. '"' },
})
