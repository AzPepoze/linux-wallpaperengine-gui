local PROBE_FEATURES = {
    "lwpe_gui_app_qml", "lwpe_gui_layout", "lwpe_gui_controls", "lwpe_gui_theme", "lwpe_gui_features_home", "lwpe_gui_features_logs",
    "lwpe_gui_features_settings", "lwpe_gui_features_wallpaper", "lwpe_gui_workshop", "lwpe_gui_features_display",
    "lwpe_gui_features_playlist", "lwpe_gui_features_filter", "lwpe_gui_features_sidebar", "lwpe_gui_preview",
}

lwpe_gui_test({
    name = "app-probe",
    kind = "tool",
    files = { "probe_main.cpp" },
    deps = { "lwpe_gui_app", "lwpe_gui_steam" },
    features = PROBE_FEATURES,
    includes = { "../home" },
    frameworks = { "QtQuickControls2" },
    version = true,
    defines = { 'LWPE_GUI_PROBE_FIXTURE_DIR="' .. path.join(os.scriptdir(), "fixtures") .. '"' },
})
