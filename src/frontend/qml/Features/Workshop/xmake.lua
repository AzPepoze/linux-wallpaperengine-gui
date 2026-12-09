wpe_qml_module({
    name = "wpe_workshop",
    uri = "Wpe.Features.Workshop",
    dir = os.scriptdir(),
    deps = { "wpe_workshop_model", "wpe_controls", "wpe_theme", "wpe_features_wallpaper", "wpe_features_sidebar", "wpe_layout", "wpe_features_filter" },
})

target("wpe_workshop")
    add_rules("qt.qrc")
    wpe_qrc_add({
        name = "wpe_workshop_assets",
        prefix = "/workshop",
        base = path.join(os.scriptdir(), "..", "..", "Layout", "icons"),
        files = { "steam.svg" },
    })
