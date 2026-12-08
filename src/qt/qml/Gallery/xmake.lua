target("wpe-gallery")
    add_rules("qt.quickapp")
    add_files("main.cpp")
    wpe_link_whole("wpe_controls", "wpe_theme")
    add_frameworks("QtQuick", "QtQuickControls2", "QtGui", "QtQml")
    wpe_qml_add_module({
        uri = "Wpe.Gallery",
        dir = os.scriptdir(),
        files = { "Gallery.qml" },
        depends = { "QtQuick" },
    })
