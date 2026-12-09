wpe_test({
    name = "preview-unit",
    files = {
        "tst_preview_strip.cpp",
        "tst_preview_player.cpp",
    },
    deps = { "wpe_preview" },
})

wpe_test({
    name = "preview-ui",
    files = { "tst_main.cpp" },
    qml = true,
    qmldir = ".",
    features = WPE_FEATURES.controls,
})
