includes("models", "steam", "app", "preview")

local locales = path.join(os.projectdir(), "assets", "i18n", "locales")
local localeFiles = {}
for _, file in ipairs(os.files(path.join(locales, "*", "*.json"))) do
    table.insert(localeFiles, path.relative(file, locales))
end

target("lwpe_gui_core")
    set_kind("static")
    add_rules("qt.static", "qt.qrc")
    add_frameworks("QtCore", "QtGui", "QtQml", "QtNetwork", "QtConcurrent")
    add_includedirs("core", "models", "platform", { public = true })
    add_headerfiles("core/*.h", "platform/*.h")
    add_files("core/*.cpp", "platform/*.cpp")
    lwpe_gui_qrc_add({ name = "lwpe_gui_locales", prefix = "/i18n/locales", base = locales, files = localeFiles })
