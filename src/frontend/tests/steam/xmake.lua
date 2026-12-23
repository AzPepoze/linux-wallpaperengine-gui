lwpe_gui_test({
    name = "steam-unit",
    files = { "tst_steam_query.cpp", "tst_steam_service.cpp", "tst_steam_live.cpp", "tst_steam_lookup.cpp", "tst_steam_home.cpp" },
    deps = { "lwpe_gui_steam" },
})
