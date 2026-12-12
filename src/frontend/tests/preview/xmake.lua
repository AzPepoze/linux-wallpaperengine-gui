lwpe_gui_test({
    name = "preview-unit",
    files = {
        "tst_preview_animation.cpp",
        "tst_preview_player.cpp",
        "tst_preview_pixels.cpp",
    },
    deps = { "lwpe_gui_preview" },
    features = LWPE_GUI_FEATURES.controls,
})

lwpe_gui_test({
    name = "preview-ui",
    files = { "tst_main.cpp" },
    qml = true,
    qmldir = ".",
    features = LWPE_GUI_FEATURES.controls,
})
