wpe_qml_module({
    name = "wpe_controls",
    uri = "Wpe.Controls",
    dir = os.scriptdir(),
    singletons = { "IconFont.qml", "ToastManager.qml", "ApplyToastManager.qml" },
    resources = { "fonts/material-icons.woff2" },
    depends = { "QtQuick" },
    deps = { "wpe_theme" },
    frameworks = { "QtQuickControls2", "QtQuickDialogs2" },
})
