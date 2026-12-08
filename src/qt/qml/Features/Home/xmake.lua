wpe_qml_module({
    name = "wpe_features_home",
    uri = "Wpe.Features.Home",
    dir = os.scriptdir(),
    deps = { "wpe_features_wallpaper", "wpe_features_sidebar", "wpe_layout" },
})
