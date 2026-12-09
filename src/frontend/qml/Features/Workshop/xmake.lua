wpe_qml_module({
    name = "wpe_workshop",
    uri = "Wpe.Features.Workshop",
    dir = os.scriptdir(),
    deps = { "wpe_workshop_model", "wpe_controls", "wpe_theme", "wpe_features_wallpaper", "wpe_features_sidebar", "wpe_layout", "wpe_features_filter" },
})
