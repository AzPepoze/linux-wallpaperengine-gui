wpe_test({
    name = "controls-ui",
    files = { "tst_main.cpp" },
    qml = true,
    qmldir = ".",
    features = WPE_FEATURES.controls,
})
