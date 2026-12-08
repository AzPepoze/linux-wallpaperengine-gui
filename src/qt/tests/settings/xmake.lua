target("wpe-settings-tests")
    set_kind("binary")
    add_rules("qt.console")
    add_files("tst_main.cpp", { rules = "qt.moc" })
    add_deps("wpe_core", "wpe_locales", { public = true })
    wpe_link_whole("wpe_features_settings", "wpe_controls", "wpe_theme")
    add_frameworks("QtQuick", "QtQuickLayouts", "QtQuickTest", "QtTest", "QtCore", "QtGui", "QtQml", "QtNetwork")
    add_tests("default", {
        runargs = { "-input", os.scriptdir() },
        envs = { QT_QPA_PLATFORM = "offscreen" },
    })

target("wpe-settings-preview")
    set_kind("binary")
    add_rules("qt.console")
    add_files("preview/main.cpp", { rules = "qt.moc" })
    add_deps("wpe_core", "wpe_locales", { public = true })
    wpe_link_whole("wpe_features_settings", "wpe_controls", "wpe_theme")
    add_frameworks("QtQuick", "QtQuickControls2", "QtQuickLayouts", "QtTest", "QtCore", "QtGui", "QtQml", "QtNetwork")
    add_defines('WPE_SETTINGS_PREVIEW_QML="' .. path.join(os.scriptdir(), "preview", "Preview.qml") .. '"')
    add_defines('WPE_QML_IMPORT_DIR="' .. path.join(os.projectdir(), "build", "qml-import") .. '"')
