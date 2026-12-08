includes("models", "steam")

local locales = path.join(os.projectdir(), "src", "frontend", "svelte", "core", "i18n", "locales")
local localeFiles = {}
for _, file in ipairs(os.files(path.join(locales, "*", "*.json"))) do
    table.insert(localeFiles, path.relative(file, locales))
end

target("wpe_core")
    set_kind("static")
    add_rules("qt.static")
    add_frameworks("QtCore", "QtGui", "QtQml", "QtNetwork")
    add_includedirs("core", "models", "platform", { public = true })
    add_headerfiles("core/*.h", "platform/*.h")
    add_files("core/*.cpp", "platform/*.cpp")

target("wpe_locales")
    set_kind("object")
    add_rules("qt.qrc")
    add_cxflags("-fPIC")
    wpe_qrc_add({ name = "wpe_locales", prefix = "/i18n/locales", base = locales, files = localeFiles })
