wpe_qml_module({
    name = "wpe_features_home",
    uri = "Wpe.Features.Home",
    dir = os.scriptdir(),
    deps = { "wpe_features_wallpaper", "wpe_features_sidebar", "wpe_features_display", "wpe_features_playlist", "wpe_features_filter", "wpe_layout" },
})
