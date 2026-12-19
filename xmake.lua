set_project("linux-wallpaperengine-gui")
set_toolchains("clang")

set_languages("c++20")
set_warnings("all", "extra", "error")
set_defaultmode("release")
add_rules("mode.debug", "mode.release")
set_policy("build.qt.automoc", true)
add_rules("plugin.compile_commands.autoupdate", {outputdir = "build"})
if is_plat("linux") and is_mode("debug") then
    add_ldflags("-fuse-ld=mold")
    add_shflags("-fuse-ld=mold")
end

if is_plat("linux") and is_mode("release") then
    local thinlto_cache = path.join(os.projectdir(), "build", ".lto_cache")
    add_cxflags("-flto=thin")
    add_ldflags("-flto=thin", "-fuse-ld=lld", "-Wl,--thinlto-cache-dir=" .. thinlto_cache)
    add_shflags("-flto=thin", "-fuse-ld=lld", "-Wl,--thinlto-cache-dir=" .. thinlto_cache)
end

if is_mode("debug") then
    add_defines("QT_QML_DEBUG")
end

add_moduledirs("xmake/modules")

includes("xmake/qt.lua")
includes("xmake/tasks/checks.lua", "xmake/tasks/lint.lua", "xmake/tasks/fmt.lua", "xmake/tasks/qmllint.lua", "xmake/tasks/dev.lua")
includes("src/frontend")
