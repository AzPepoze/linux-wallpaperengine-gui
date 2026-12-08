target("tst_log_model")
    set_kind("binary")
    add_rules("qt.console")
    add_files("tst_log_model.cpp", { rules = "qt.moc" })
    add_deps("wpe_core", "wpe_locales", { public = true })
    add_frameworks("QtTest", "QtCore", "QtGui", "QtQml", "QtNetwork")
    add_tests("default")

target("tst_logs_view")
    set_kind("binary")
    add_rules("qt.console")
    add_files("tst_main.cpp", { rules = "qt.moc" })
    add_deps("wpe_core", "wpe_locales", { public = true })
    wpe_link_whole("wpe_features_logs", "wpe_controls", "wpe_theme")
    add_frameworks("QtQuick", "QtQuickTest", "QtTest", "QtCore", "QtGui", "QtQml", "QtNetwork")
    add_tests("default", {
        runargs = { "-input", os.scriptdir() },
        envs = { QT_QPA_PLATFORM = "offscreen" },
    })

target("wpe_logs_screenshot")
    set_kind("binary")
    add_rules("qt.console")
    add_files("logs_screenshot.cpp", { rules = "qt.moc" })
    add_deps("wpe_core", "wpe_locales", { public = true })
    wpe_link_whole("wpe_features_logs", "wpe_controls", "wpe_theme")
    add_frameworks("QtQuick", "QtQuickControls2", "QtTest", "QtCore", "QtGui", "QtQml", "QtNetwork")
    add_defines('WPE_QML_IMPORT_DIR="' .. path.join(os.projectdir(), "build", "qml-import") .. '"')
    add_defines('WPE_LOGS_SHOT_QML="' .. path.join(os.scriptdir(), "ShotWindow.qml") .. '"')
