target("wpe-qml-tests")
    set_kind("binary")
    add_rules("qt.console")
    add_files("tst_main.cpp", { rules = "qt.moc" })
    wpe_link_whole("wpe_controls", "wpe_theme")
    add_frameworks("QtQuickTest", "QtTest", "QtQuick", "QtGui", "QtQml")
    wpe_add_tests({        runargs = { "-input", os.scriptdir() },
    })
