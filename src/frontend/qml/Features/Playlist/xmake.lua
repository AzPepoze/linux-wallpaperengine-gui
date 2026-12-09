wpe_qml_module({
    name = "wpe_features_playlist",
    uri = "Wpe.Features.Playlist",
    dir = os.scriptdir(),
    deps = { "wpe_features_wallpaper", "wpe_features_display", "wpe_controls", "wpe_theme" },
    singletons = { "PlaylistState.qml" },
})
