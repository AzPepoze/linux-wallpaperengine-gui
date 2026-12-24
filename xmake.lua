set_project("linux-wallpaperengine-gui")
set_toolchains("clang")

set_languages("c++20")
set_warnings("all", "extra", "error")
set_defaultmode("release")
add_rules("mode.debug", "mode.release")
set_policy("build.qt.automoc", true)
add_rules("plugin.compile_commands.autoupdate", {outputdir = "build"})
if is_plat("linux") then
    local thinlto_cache = path.join(os.projectdir(), "build", ".lto_cache")
    if is_mode("release") then
        add_cxflags("-flto=thin")
        add_ldflags("-flto=thin", "-fuse-ld=lld", "-Wl,--thinlto-cache-dir=" .. thinlto_cache, {force = true})
        add_shflags("-flto=thin", "-fuse-ld=lld", "-Wl,--thinlto-cache-dir=" .. thinlto_cache, {force = true})
    else
        add_ldflags("-fuse-ld=lld", {force = true})
        add_shflags("-fuse-ld=lld", {force = true})
    end
end

if is_mode("debug") then
    add_defines("QT_QML_DEBUG")
end

add_moduledirs("xmake/modules")

includes("xmake/qt.lua")
includes("xmake/tasks/checks.lua", "xmake/tasks/lint.lua", "xmake/tasks/fmt.lua", "xmake/tasks/qmllint.lua", "xmake/tasks/dev.lua")
includes("src/frontend")
