-- `qmake` in PATH is Qt5 on some distros; default xmake Qt detection to a system Qt6 dir when one exists (<sdk>)
for _, dir in ipairs({"/usr/lib/qt6", "/usr/lib64/qt6"}) do
    if os.isdir(dir .. "/bin") then
        set_config("qt", dir)
        break
    end
end

set_project("linux-wallpaperengine-gui")
set_version("0.1.0")

set_languages("c++20")
set_warnings("all", "extra", "error")
set_defaultmode("release")
add_rules("mode.debug", "mode.release")
set_policy("build.qt.automoc", true)
add_rules("plugin.compile_commands.autoupdate", {outputdir = "build"})

includes("xmake/qt.lua")
includes("src/qt", "prototype/qml")

task("qmllint")
    set_menu({ usage = "xmake qmllint", description = "Run qmllint over the Qt QML sources" })
    on_run(function ()
        import("detect.sdks.find_qt")

        local qmlRoot = path.join(os.projectdir(), "src", "qt", "qml")
        local importRoot = path.join(os.projectdir(), "build", "qml-import")
        for _, qmldir in ipairs(os.files(path.join(qmlRoot, "**", "qmldir"))) do
            local uri = io.readfile(qmldir):match("module%s+(%S+)")
            local dir = path.join(importRoot, (uri:gsub("%.", "/")))
            os.mkdir(dir)
            os.cp(qmldir, path.join(dir, "qmldir"))
            local moduleDir = path.directory(qmldir)
            for _, file in ipairs(table.join(os.files(path.join(moduleDir, "*.qml")), os.files(path.join(moduleDir, "*.js")))) do
                local link = path.join(dir, path.filename(file))
                os.tryrm(link)
                os.ln(file, link)
            end
        end

        local qt = assert(find_qt(nil), "Qt 6 SDK not found, set it with xmake f --qt=<Qt 6 dir>")
        local qmllint = path.join(qt.bindir, "qmllint")
        local args = { "--bare", "-I", importRoot, "-I", qt.qmldir }
        for _, file in ipairs(os.files(path.join(qmlRoot, "**.qml"))) do
            table.insert(args, file)
        end
        os.execv(qmllint, args)
    end)
