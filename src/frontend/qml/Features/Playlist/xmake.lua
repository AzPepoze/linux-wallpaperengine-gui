lwpe_gui_qml_module({
    name = "lwpe_gui_features_playlist",
    uri = "LwpeGui.Features.Playlist",
    dir = os.scriptdir(),
    deps = { "lwpe_gui_features_wallpaper", "lwpe_gui_features_display", "lwpe_gui_controls", "lwpe_gui_layout", "lwpe_gui_theme" },
    singletons = { "PlaylistState.qml" },
})
