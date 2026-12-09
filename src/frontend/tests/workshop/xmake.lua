local WORKSHOP_FEATURES = table.join(WPE_FEATURES.workshop, WPE_FEATURES.wallpaper, WPE_FEATURES.sidebar,
    WPE_FEATURES.layout, WPE_FEATURES.controls, WPE_FEATURES.filter)

wpe_test({
    name = "workshop-unit",
    files = { "tst_workshop_model.cpp" },
    deps = { "wpe_workshop_model" },
})

wpe_test({
    name = "workshop-ui",
    files = { "tst_main.cpp" },
    qml = true,
    qmldir = ".",
    deps = { "wpe_workshop_model" },
    features = WORKSHOP_FEATURES,
})

wpe_test({
    name = "workshop-shot",
    kind = "tool",
    files = { "shot_main.cpp" },
    deps = { "wpe_steam", "wpe_workshop_model" },
    features = WORKSHOP_FEATURES,
    defines = { 'WPE_SHOT_QML_FILE="' .. path.join(os.scriptdir(), "Shot.qml") .. '"' },
})
