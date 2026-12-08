local wpeQt = path.join(os.scriptdir(), "..", "..", "src", "qt")

target("wallpaper_core")
    set_kind("static")
    add_rules("qt.static")
    add_frameworks("QtCore", "QtNetwork")
    add_includedirs(path.join(wpeQt, "src", "core"), path.join(wpeQt, "src", "models"), { public = true })
    add_headerfiles(path.join(wpeQt, "src", "core", "*.h"), path.join(wpeQt, "src", "models", "*.h"))
    add_files(path.join(wpeQt, "src", "core", "backend_client.cpp"))
    add_files(path.join(wpeQt, "src", "core", "log_categories.cpp"))
    add_files(path.join(wpeQt, "src", "models", "wallpaper_model.cpp"))

target("wallpaper-proto")
    add_rules("qt.quickapp")
    add_files("src/main.cpp")
    add_deps("wallpaper_core", { public = true })
    wpe_link_whole("wpe_controls", "wpe_theme")
    add_frameworks("QtQuick")
    wpe_qml_add_module({
        uri = "WallpaperProto",
        dir = os.scriptdir(),
        files = { "qml/Main.qml", "qml/WallpaperCard.qml" },
    })

for _, name in ipairs({ "tst_backend_client", "tst_wallpaper_model" }) do
    target("proto_" .. name)
        set_kind("binary")
        add_rules("qt.console")
        add_files(path.join(wpeQt, "tests", "core", name .. ".cpp"), { rules = "qt.moc" })
        add_deps("wallpaper_core", { public = true })
        add_frameworks("QtTest", "QtCore", "QtNetwork")
        add_tests("default")
end
