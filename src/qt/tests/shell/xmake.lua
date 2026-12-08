target("wpe-shell-tests")
    set_kind("binary")
    add_rules("qt.console")
    add_files("tst_main.cpp", { rules = "qt.moc" })
    add_deps("wpe_core", "wpe_locales", { public = true })
    wpe_link_whole("wpe_layout", "wpe_controls", "wpe_theme")
    add_frameworks("QtQuick", "QtQuickControls2", "QtQuickTest", "QtTest", "QtCore", "QtGui", "QtQml", "QtNetwork")
    add_tests("default", {
        runargs = { "-input", os.scriptdir() },
        envs = { QT_QPA_PLATFORM = "offscreen" },
    })
