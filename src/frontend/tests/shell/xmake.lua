wpe_test({
    name = "shell-ui",
    files = { "tst_main.cpp" },
    qml = true,
    qmldir = ".",
    features = table.join(WPE_FEATURES.layout, WPE_FEATURES.controls),
    frameworks = { "QtQuickControls2" },
})
