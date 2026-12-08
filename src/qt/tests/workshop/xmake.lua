target("tst_workshop_model")
    set_kind("binary")
    add_rules("qt.console")
    add_files("tst_workshop_model.cpp", { rules = "qt.moc" })
    add_deps("wpe_workshop_model", { public = true })
    add_frameworks("QtTest", "QtCore")
    add_tests("default")

target("wpe-workshop-tests")
    set_kind("binary")
    add_rules("qt.console")
    add_files("tst_main.cpp", { rules = "qt.moc" })
    add_deps("wpe_workshop_model", { public = true })
    wpe_link_whole("wpe_workshop", "wpe_features_wallpaper", "wpe_features_sidebar", "wpe_layout", "wpe_controls", "wpe_theme", "wpe_features_filter")
    add_frameworks("QtQuick", "QtQuickTest", "QtTest", "QtCore", "QtGui", "QtQml", "QtNetwork")
    add_tests("default", {
        runargs = { "-input", os.scriptdir() },
        envs = { QT_QPA_PLATFORM = "offscreen" },
    })

target("wpe-workshop-shot")
    set_kind("binary")
    add_rules("qt.console")
    add_files("shot_main.cpp", { rules = "qt.moc" })
    add_deps("wpe_core", "wpe_steam", "wpe_workshop_model", { public = true })
    wpe_link_whole("wpe_workshop", "wpe_features_wallpaper", "wpe_features_sidebar", "wpe_layout", "wpe_controls", "wpe_theme", "wpe_features_filter")
    add_frameworks("QtQuick", "QtTest", "QtCore", "QtGui", "QtQml", "QtNetwork")
    add_defines('WPE_SHOT_QML_FILE="' .. path.join(os.scriptdir(), "Shot.qml") .. '"')
    add_tests("default", {
        runargs = { path.join(os.projectdir(), "build", "workshop.png"), "1200", "800" },
        envs = { QT_QPA_PLATFORM = "offscreen" },
    })
