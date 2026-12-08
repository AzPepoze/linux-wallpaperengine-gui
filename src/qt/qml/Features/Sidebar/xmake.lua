wpe_qml_module({
    name = "wpe_features_sidebar",
    uri = "Wpe.Features.Sidebar",
    dir = os.scriptdir(),
    deps = { "wpe_controls", "wpe_features_wallpaper", "wpe_theme" },
    singletons = { "SidebarState.qml" },
})
