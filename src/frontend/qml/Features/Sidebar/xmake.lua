lwpe_gui_qml_module({
    name = "lwpe_gui_features_sidebar",
    uri = "LwpeGui.Features.Sidebar",
    dir = os.scriptdir(),
    deps = { "lwpe_gui_controls", "lwpe_gui_features_wallpaper", "lwpe_gui_theme" },
    singletons = { "SidebarState.qml" },
})
