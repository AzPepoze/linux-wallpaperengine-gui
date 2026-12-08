wpe_qml_module({
    name = "wpe_features_logs",
    uri = "Wpe.Features.Logs",
    dir = os.scriptdir(),
    deps = { "wpe_controls", "wpe_theme" },
    frameworks = { "QtQuickControls2", "QtQuickDialogs2" },
})
