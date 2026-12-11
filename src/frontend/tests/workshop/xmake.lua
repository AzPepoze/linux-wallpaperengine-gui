local WORKSHOP_FEATURES = table.join(LWPE_GUI_FEATURES.workshop, LWPE_GUI_FEATURES.wallpaper, LWPE_GUI_FEATURES.sidebar,
    LWPE_GUI_FEATURES.layout, LWPE_GUI_FEATURES.controls, LWPE_GUI_FEATURES.filter)

lwpe_gui_test({
    name = "workshop-unit",
    files = { "tst_workshop_model.cpp" },
    deps = { "lwpe_gui_workshop_model" },
})

lwpe_gui_test({
    name = "workshop-ui",
    files = { "tst_main.cpp" },
    qml = true,
    qmldir = ".",
    deps = { "lwpe_gui_workshop_model" },
    features = WORKSHOP_FEATURES,
})

lwpe_gui_test({
    name = "workshop-shot",
    kind = "tool",
    files = { "shot_main.cpp" },
    deps = { "lwpe_gui_steam", "lwpe_gui_workshop_model" },
    features = WORKSHOP_FEATURES,
    defines = { 'LWPE_GUI_SHOT_QML_FILE="' .. path.join(os.scriptdir(), "Shot.qml") .. '"' },
})
