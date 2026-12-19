target("lwpe-gui-gallery")
    set_default(false)
    add_rules("qt.quickapp")
    add_files("main.cpp")
    lwpe_gui_link_whole("lwpe_gui_controls", "lwpe_gui_theme")
    add_frameworks("QtQuick", "QtQuickControls2", "QtGui", "QtQml")
    lwpe_gui_qml_add_module({
        uri = "LwpeGui.Gallery",
        dir = os.scriptdir(),
        files = { "Gallery.qml" },
        depends = { "QtQuick" },
    })
