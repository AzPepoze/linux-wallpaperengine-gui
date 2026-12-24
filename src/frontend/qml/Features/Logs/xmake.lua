lwpe_gui_qml_module({
    name = "lwpe_gui_features_logs",
    uri = "LwpeGui.Features.Logs",
    dir = os.scriptdir(),
    deps = { "lwpe_gui_controls", "lwpe_gui_theme" },
    frameworks = { "QtQuickControls2", "QtQuickDialogs2" },
})
