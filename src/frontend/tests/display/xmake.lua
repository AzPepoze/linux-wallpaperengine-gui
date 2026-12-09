local DISPLAY_FEATURES = table.join(WPE_FEATURES.display, WPE_FEATURES.wallpaper, WPE_FEATURES.controls)

wpe_test({
    name = "display-ui",
    files = { "tst_display_main.cpp", "qml_fixture.cpp" },
    headers = { "qml_fixture.h", "request_probe.h" },
    qml = true,
    features = DISPLAY_FEATURES,
    includes = { "../home" },
})

wpe_test({
    name = "display-shot",
    kind = "tool",
    files = { "display_screenshot.cpp", "qml_fixture.cpp" },
    headers = { "qml_fixture.h", "request_probe.h" },
    features = DISPLAY_FEATURES,
    includes = { "../home" },
    frameworks = { "QtQuickTest" },
})
