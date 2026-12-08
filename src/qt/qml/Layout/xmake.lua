wpe_qml_module({
    name = "wpe_layout",
    uri = "Wpe.Layout",
    dir = os.scriptdir(),
    singletons = { "Navigation.qml", "Overlays.qml", "Strings.qml" },
    resources = { "icons/steam.png" },
    deps = { "wpe_controls", "wpe_theme" },
    frameworks = { "QtQuickControls2" },
})
