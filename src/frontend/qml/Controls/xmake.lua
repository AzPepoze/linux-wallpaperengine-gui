lwpe_gui_qml_module({
    name = "lwpe_gui_controls",
    uri = "LwpeGui.Controls",
    dir = os.scriptdir(),
    singletons = { "IconFont.qml", "ToastManager.qml", "ApplyToastManager.qml", "Strings.qml" },
    resources = { "fonts/material-icons.woff2" },
    depends = { "QtQuick" },
    deps = { "lwpe_gui_theme" },
    frameworks = { "QtQuickControls2", "QtQuickDialogs2" },
})
