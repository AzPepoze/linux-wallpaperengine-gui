wpe_test({
    name = "steam-unit",
    files = { "tst_steam_query.cpp", "tst_steam_service.cpp", "tst_steam_live.cpp", "tst_steam_lookup.cpp" },
    deps = { "wpe_steam" },
})
