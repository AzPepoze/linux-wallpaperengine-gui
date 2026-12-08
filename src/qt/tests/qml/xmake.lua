target("wpe-qml-tests")
    set_kind("binary")
    add_rules("qt.console")
    add_files("tst_main.cpp", { rules = "qt.moc" })
    wpe_link_whole("wpe_controls", "wpe_theme")
    add_frameworks("QtQuickTest", "QtTest", "QtQuick", "QtGui", "QtQml")
    add_tests("default", {
        runargs = { "-input", os.scriptdir() },
        envs = { QT_QPA_PLATFORM = "offscreen" },
    })
