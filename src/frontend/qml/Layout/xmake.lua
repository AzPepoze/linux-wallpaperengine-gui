lwpe_gui_qml_module({
    name = "lwpe_gui_layout",
    uri = "LwpeGui.Layout",
    dir = os.scriptdir(),
    singletons = { "Navigation.qml", "Overlays.qml", "Strings.qml" },
    resources = { "icons/steam.svg" },
    deps = { "lwpe_gui_controls", "lwpe_gui_theme" },
    frameworks = { "QtQuickControls2" },
})
