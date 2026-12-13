lwpe_gui_qml_module({
    name = "lwpe_gui_theme",
    uri = "LwpeGui.Theme",
    dir = os.scriptdir(),
    singletons = { "Theme.qml" },
    resources = {
        "fonts/Inter-Regular.ttf",
        "fonts/Inter-Medium.ttf",
        "fonts/Inter-SemiBold.ttf",
        "fonts/Inter-Bold.ttf",
    },
})
