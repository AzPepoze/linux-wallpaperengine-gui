lwpe_gui_test({
    name = "settings-unit",
    files = { "tst_engine_options.cpp" },
    features = LWPE_GUI_FEATURES.settings,
    frameworks = { "QtQuickLayouts" },
})

target("settings-unit")
    lwpe_gui_qrc_add({
        name = "settings_unit_resources",
        prefix = "/tests/settings",
        base = os.projectdir(),
        files = { ".agents/ui-harness/fake-engine-options.json", "assets/i18n/locales/en/settings.json" },
    })
