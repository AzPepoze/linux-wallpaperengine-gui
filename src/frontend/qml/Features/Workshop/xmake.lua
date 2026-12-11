lwpe_gui_qml_module({
    name = "lwpe_gui_workshop",
    uri = "LwpeGui.Features.Workshop",
    dir = os.scriptdir(),
    deps = { "lwpe_gui_workshop_model", "lwpe_gui_controls", "lwpe_gui_theme", "lwpe_gui_features_wallpaper", "lwpe_gui_features_sidebar", "lwpe_gui_layout", "lwpe_gui_features_filter" },
})
