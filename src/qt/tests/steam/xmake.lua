for _, name in ipairs({ "tst_steam_query", "tst_steam_service", "tst_steam_live", "tst_steam_lookup" }) do
    target(name)
        set_kind("binary")
        add_rules("qt.console")
        add_files(name .. ".cpp", { rules = "qt.moc" })
        add_deps("wpe_steam", { public = true })
        add_frameworks("QtTest", "QtCore")
        add_tests("default")
end
