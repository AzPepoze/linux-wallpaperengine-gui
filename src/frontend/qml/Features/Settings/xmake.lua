lwpe_gui_qml_module({
    name = "lwpe_gui_features_settings",
    uri = "LwpeGui.Features.Settings",
    dir = os.scriptdir(),
    resources = { "assets/app-icon.png", "assets/github.svg" },
    deps = { "lwpe_gui_controls" },
    frameworks = { "QtQuickLayouts" },
})
