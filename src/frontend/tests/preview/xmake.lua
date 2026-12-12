lwpe_gui_test({
    name = "preview-unit",
    files = {
        "tst_preview_animation.cpp",
        "tst_preview_player.cpp",
    },
    deps = { "lwpe_gui_preview" },
    features = LWPE_GUI_FEATURES.controls,
})
