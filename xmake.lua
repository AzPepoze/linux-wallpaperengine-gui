set_project("linux-wallpaperengine-gui")

set_languages("c++20")
set_warnings("all", "extra", "error")
set_defaultmode("release")
add_rules("mode.debug", "mode.release")
set_policy("build.qt.automoc", true)
add_rules("plugin.compile_commands.autoupdate", {outputdir = "build"})

if is_mode("debug") then
    add_defines("QT_QML_DEBUG")
end

add_moduledirs("xmake/modules")

includes("xmake/qt.lua")
includes("xmake/tasks/checks.lua", "xmake/tasks/lint.lua", "xmake/tasks/fmt.lua", "xmake/tasks/qmllint.lua", "xmake/tasks/dev.lua", "xmake/tasks/probe.lua")
includes("src/frontend")
