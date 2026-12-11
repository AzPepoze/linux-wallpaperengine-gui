local DISPLAY_FEATURES = table.join(LWPE_GUI_FEATURES.display, LWPE_GUI_FEATURES.wallpaper, LWPE_GUI_FEATURES.controls)

lwpe_gui_test({
    name = "display-ui",
    files = { "tst_display_main.cpp", "qml_fixture.cpp" },
    headers = { "qml_fixture.h", "request_probe.h" },
    qml = true,
    features = DISPLAY_FEATURES,
    includes = { "../home" },
})

lwpe_gui_test({
    name = "display-shot",
    kind = "tool",
    files = { "display_screenshot.cpp", "qml_fixture.cpp" },
    headers = { "qml_fixture.h", "request_probe.h" },
    features = DISPLAY_FEATURES,
    includes = { "../home" },
    frameworks = { "QtQuickTest" },
})
