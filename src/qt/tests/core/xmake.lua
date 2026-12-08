for _, name in ipairs({
    "tst_backend_client",
    "tst_wallpaper_model",
    "tst_logger",
    "tst_i18n",
    "tst_median_cut",
    "tst_settings_store",
    "tst_theme_engine",
}) do
    target(name)
        set_kind("binary")
        add_rules("qt.console")
        add_files(name .. ".cpp", { rules = "qt.moc" })
        add_deps("wpe_core", "wpe_locales", { public = true })
        add_frameworks("QtTest", "QtCore", "QtGui", "QtQml", "QtNetwork")
        add_tests("default")
end
