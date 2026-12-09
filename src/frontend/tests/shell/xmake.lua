target("wpe-shell-tests")
    set_kind("binary")
    add_rules("qt.console")
    add_files("tst_main.cpp", { rules = "qt.moc" })
    add_deps("wpe_core", { public = true })
    wpe_link_whole("wpe_layout", "wpe_controls", "wpe_theme")
    add_frameworks("QtQuick", "QtQuickControls2", "QtQuickTest", "QtTest", "QtCore", "QtGui", "QtQml", "QtNetwork")
    wpe_add_tests({        runargs = { "-input", os.scriptdir() },
    })
