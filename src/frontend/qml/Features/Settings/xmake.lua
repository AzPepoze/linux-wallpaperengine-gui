wpe_qml_module({
    name = "wpe_features_settings",
    uri = "Wpe.Features.Settings",
    dir = os.scriptdir(),
    resources = { "assets/app-icon.png", "assets/github.svg" },
    deps = { "wpe_controls" },
    frameworks = { "QtQuickLayouts" },
})
