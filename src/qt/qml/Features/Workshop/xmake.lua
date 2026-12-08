target("wpe_workshop_assets")
    set_kind("object")
    add_rules("qt.qrc")
    add_cxflags("-fPIC")
    wpe_qrc_add({
        name = "wpe_workshop_assets",
        prefix = "/workshop",
        base = path.join(os.projectdir(), "src", "frontend", "svelte", "ui", "icons"),
        files = { "steam.png" },
    })

wpe_qml_module({
    name = "wpe_workshop",
    uri = "Wpe.Features.Workshop",
    dir = os.scriptdir(),
    deps = { "wpe_workshop_model", "wpe_workshop_assets", "wpe_controls", "wpe_theme" },
})
