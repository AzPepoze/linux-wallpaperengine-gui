-- ============================
-- Config
-- ============================

local QML_VERSION = "1.0"
local QT6_DIRS = { "/usr/lib/qt6", "/usr/lib64/qt6" }
local TEST_FRAMEWORKS = { "QtTest", "QtCore", "QtGui", "QtQml", "QtNetwork", "QtQuick" }
local QML_TEST_FRAMEWORKS = { "QtQuickTest" }
local HEADLESS_SOURCE = "src/frontend/tests/headless_env.cpp"
local UNIT_MAIN_SOURCE = "src/frontend/tests/test_main.cpp"
local DEFAULT_QML_DIR = "qml"
local MOC_DEPFILE_MARKER = "lwpe-gui-qt-moc-depfile-1"

-- Libraries each feature brings to a test target; domain tests combine them.
LWPE_GUI_FEATURES = {
    controls = { "lwpe_gui_controls", "lwpe_gui_theme", "lwpe_gui_preview" },
    layout = { "lwpe_gui_layout" },
    wallpaper = { "lwpe_gui_features_wallpaper" },
    display = { "lwpe_gui_features_display" },
    filter = { "lwpe_gui_features_filter" },
    home = { "lwpe_gui_features_home" },
    logs = { "lwpe_gui_features_logs" },
    playlist = { "lwpe_gui_features_playlist" },
    settings = { "lwpe_gui_features_settings" },
    sidebar = { "lwpe_gui_features_sidebar" },
    workshop = { "lwpe_gui_workshop" },
}

-- Qt 6 SDK found in a system dir; `qmake` in PATH is Qt5 on some distros.
for _, dir in ipairs(QT6_DIRS) do
    if os.isdir(dir .. "/bin") then
        set_config("qt", dir)
        break
    end
end

-- ============================
-- Helpers
-- ============================

local function list(values)
    if values == nil then
        return {}
    end
    return type(values) == "table" and values or { values }
end

local function module_prefix(uri)
    return ":/qt/qml/" .. uri:gsub("%.", "/") .. "/"
end

local function type_entry(file, singleton)
    local line = path.basename(file) .. " " .. QML_VERSION .. " " .. file
    if singleton then
        return "singleton " .. line
    end
    return line
end

local function qmldir_text(uri, files, singletons, depends)
    local singletonSet = {}
    for _, file in ipairs(singletons) do
        singletonSet[file] = true
    end
    local lines = { "module " .. uri, "prefer " .. module_prefix(uri) }
    for _, file in ipairs(files) do
        if singletonSet[file] then
            table.insert(lines, type_entry(file, true))
        end
    end
    for _, file in ipairs(files) do
        if not singletonSet[file] then
            table.insert(lines, type_entry(file, false))
        end
    end
    for _, module in ipairs(depends) do
        table.insert(lines, "depends " .. module)
    end
    return table.concat(lines, "\n") .. "\n"
end

local function qml_files(opts)
    if opts.files then
        return opts.files
    end
    local files = {}
    for _, pattern in ipairs({ "*.qml", "*.js" }) do
        for _, file in ipairs(os.files(path.join(opts.dir, pattern))) do
            table.insert(files, path.relative(file, opts.dir))
        end
    end
    table.sort(files)
    return files
end

local function qrc_text(prefix, base, files)
    local lines = { '<!DOCTYPE RCC><RCC version="1.0">', '<qresource prefix="' .. prefix .. '">' }
    for _, file in ipairs(files) do
        table.insert(lines, '  <file alias="' .. file .. '">' .. path.join(base, file) .. "</file>")
    end
    table.insert(lines, "</qresource>")
    table.insert(lines, "</RCC>")
    return table.concat(lines, "\n") .. "\n"
end

local function sorted_unique(values)
    local seen = {}
    local result = {}
    for _, value in ipairs(values) do
        local item = tostring(value)
        if not seen[item] then
            seen[item] = true
            table.insert(result, item)
        end
    end
    table.sort(result)
    return result
end

-- ============================
-- Rules
-- ============================

-- Replaces built-in qt.moc: upstream compiles moc_*.cpp via batchcmds:compile (no depfile)
-- and only add_depfiles(sourcefile), so a header a moc'd header includes never retriggers
-- its moc object (stale class size, heap corruption). This copy also feeds the previous
-- build's moc (--output-dep-file) and compiler (-MMD) depfiles into add_depfiles, so
-- transitive includes retrigger moc + compile. Drop when upstream records depfiles.
rule("qt.moc")
    add_deps("qt.env")
    add_orders("qt.ui", "qt.moc")
    set_extensions(".h", ".hpp")

    on_config(function (target)
        import("lib.detect.find_file")
        import("utils", { rootdir = path.join(os.programdir(), "rules/qt/moc"), alias = "qt_moc_utils" })

        import("lwpe_gui.deps")
        deps.check_build()
        local qt = target:data("qt")
        local search_dirs = {}
        if qt.bindir_host then table.insert(search_dirs, qt.bindir_host) end
        if qt.bindir then table.insert(search_dirs, qt.bindir) end
        if qt.libexecdir_host then table.insert(search_dirs, qt.libexecdir_host) end
        if qt.libexecdir then table.insert(search_dirs, qt.libexecdir) end
        local moc = find_file(is_host("windows") and "moc.exe" or "moc", search_dirs)
        target:data_set("qt.moc", moc)

        if target:policy("build.qt.automoc") then
            local moc_headers = qt_moc_utils.detect_moc_headers(target)
            if #moc_headers > 0 then
                target:add("files", moc_headers)
            end
        end
    end)

    before_buildcmd_file(function (target, batchcmds, sourcefile, opt)
        import("core.tool.compiler")
        import("utils", { rootdir = path.join(os.programdir(), "rules/qt/moc"), alias = "qt_moc_utils" })

        local moc = target:data("qt.moc")
        if not qt_moc_utils.need_moc(target, sourcefile) then
            return
        end

        -- Dependencies from a Makefile-style depfile of the previous build, sorted so the
        -- saved depend list is stable (xmake compares the list exactly on the next build).
        -- Defined here because io is only available inside rule callbacks.
        local function depfile_deps(depfile)
            if not depfile or not os.isfile(depfile) then
                return {}
            end
            local text = io.readfile(depfile, { continuation = "\\" })
            if not text or text == "" then
                return {}
            end
            import("core.tools.gcc.parse_deps", { alias = "gcc_parse_deps" })
            local deps = gcc_parse_deps.main(text)
            table.sort(deps)
            return deps
        end

        local basename = path.basename(sourcefile)
        local filename_moc = "moc_" .. basename .. ".cpp"
        if sourcefile:endswith(".cpp") then
            filename_moc = basename .. ".moc"
        end
        local sourcefile_moc = target:autogenfile(path.join(path.directory(sourcefile), filename_moc))
        local objectfile = target:objectfile(sourcefile_moc)
        table.insert(target:objectfiles(), objectfile)
        batchcmds:show_progress(opt.progress, "${color.build.object}compiling.qt.moc %s", sourcefile)

        local function values_from_target(name)
            local values = {}
            for _, value in ipairs((target:get_from(name, "*"))) do
                table.join2(values, value)
            end
            return table.unique(values)
        end

        local define_flags = compiler.map_flags("cxx", "define", values_from_target("defines")) or {}
        local flags = {}
        table.join2(flags, define_flags)
        local pathmaps = {
            { "includedirs", "includedir" },
            { "sysincludedirs", "includedir" },
            { "frameworkdirs", "frameworkdir" }
        }
        for _, pathmap in ipairs(pathmaps) do
            for _, item in ipairs(values_from_target(pathmap[1])) do
                local pathitem = path(item, function (p)
                    local mapped = table.unwrap(compiler.map_flags("cxx", pathmap[2], p))
                    if mapped then
                        mapped = mapped:gsub("\\", "/")
                    end
                    return mapped
                end)
                if not pathitem:empty() then
                    table.insert(flags, pathitem)
                end
            end
        end
        local user_flags = target:get("qt.moc.flags") or {}

        local moc_depfile = sourcefile_moc .. ".d"
        batchcmds:mkdir(path.directory(sourcefile_moc))
        batchcmds:vrunv(moc, table.join(user_flags, flags,
            { "--output-dep-file", "--dep-file-path", moc_depfile },
            path(sourcefile), "-o", path(sourcefile_moc)))

        local gcc_depfile
        if qt_moc_utils.has_q_private_slot(sourcefile) or sourcefile_moc:endswith(".moc") then
            target:add("includedirs", path.directory(sourcefile_moc))
            local objectfiles = target:objectfiles()
            for idx, item in ipairs(objectfiles) do
                if item == target:objectfile(sourcefile_moc) then
                    table.remove(objectfiles, idx)
                    break
                end
            end
            batchcmds:set_depmtime(os.mtime(sourcefile_moc))
            batchcmds:set_depcache(target:dependfile(sourcefile_moc))
        else
            gcc_depfile = objectfile .. ".d"
            local compinst = compiler.load("cxx", { target = target })
            local toolname = (compinst and compinst:name()) or ""
            if toolname == "gcc" or toolname == "gxx" or toolname:startswith("clang") then
                local compflags = compinst:compflags({ target = target, sourcefile = sourcefile_moc })
                batchcmds:compile(sourcefile_moc, objectfile,
                    { compflags = table.join(compflags, { "-MMD", "-MF", gcc_depfile }) })
            else
                batchcmds:compile(sourcefile_moc, objectfile)
            end
            batchcmds:set_depmtime(os.mtime(objectfile))
            batchcmds:set_depcache(target:dependfile(objectfile))
        end

        local depfiles = { sourcefile }
        table.join2(depfiles, depfile_deps(moc_depfile))
        if gcc_depfile then
            table.join2(depfiles, depfile_deps(gcc_depfile))
        end
        batchcmds:add_depfiles(table.unpack(sorted_unique(depfiles)))

        -- Include dirs are excluded: the .moc branch adds one during generation, so it
        -- would differ between the first and second pass in the same process.
        local depvalues = { MOC_DEPFILE_MARKER, tostring(moc) }
        for _, flag in ipairs(table.join(user_flags, define_flags)) do
            table.insert(depvalues, tostring(flag))
        end
        batchcmds:add_depvalues(table.unpack(depvalues))
    end)

-- Writes the qmldir of a QML module into the target dir when the target is configured.
-- The qmldir is packed into the module qrc, so it is added as a file of the target.
-- Values: lwpe_gui.qml.uri, lwpe_gui.qml.file, lwpe_gui.qml.singleton, lwpe_gui.qml.depends
rule("lwpe_gui.qml.module")
    on_config(function (target)
        local qmldir = path.join(target:scriptdir(), "qmldir")
        local text = qmldir_text(target:values("lwpe_gui.qml.uri"), list(target:values("lwpe_gui.qml.file")),
            list(target:values("lwpe_gui.qml.singleton")), list(target:values("lwpe_gui.qml.depends")))
        import("lwpe_gui.files").write_if_changed(qmldir, text)
        target:add("files", qmldir, { rules = "qt.qml.resource" })
    end)

-- Adds LWPE_GUI_APP_VERSION from VERSION at the project root. Read here because io is only
-- available inside rule callbacks.
rule("lwpe_gui.package.version")
    on_config(function (target)
        local text = io.readfile(path.join(os.projectdir(), "VERSION"))
        local version = assert(text:match("^%s*(%S+)%s*$"), "version not found in VERSION")
        target:add("defines", 'LWPE_GUI_APP_VERSION="' .. version .. '"')
    end)

-- Writes <name>.qrc into the target dir when the target is configured. Values:
-- lwpe_gui.qrc.name, lwpe_gui.qrc.prefix, lwpe_gui.qrc.base, lwpe_gui.qrc.file (one alias per value)
rule("lwpe_gui.qrc")
    on_config(function (target)
        local qrc = path.join(target:scriptdir(), target:values("lwpe_gui.qrc.name") .. ".qrc")
        import("lwpe_gui.files").write_if_changed(qrc, qrc_text(target:values("lwpe_gui.qrc.prefix"),
            target:values("lwpe_gui.qrc.base"), list(target:values("lwpe_gui.qrc.file"))))
        target:add("files", qrc)
    end)

-- ============================
-- Main logic
-- ============================

-- Adds the lwpe_gui.package.version rule to the current target (LWPE_GUI_APP_VERSION from VERSION).
function lwpe_gui_add_package_version()
    add_rules("lwpe_gui.package.version")
end

-- Adds a generated qrc to the current target. The rcc name is the qrc basename, so
-- Q_INIT_RESOURCE(name) matches it. Options:
--   name    qrc basename, e.g. "steam_resources"
--   prefix  qresource prefix, e.g. "/steam"
--   base    directory the files are relative to (default: target dir)
--   files   files relative to base
function lwpe_gui_qrc_add(opts)
    add_rules("lwpe_gui.qrc")
    add_values("lwpe_gui.qrc.name", opts.name)
    add_values("lwpe_gui.qrc.prefix", opts.prefix)
    add_values("lwpe_gui.qrc.base", opts.base or os.scriptdir())
    for _, file in ipairs(opts.files) do
        add_values("lwpe_gui.qrc.file", file)
    end
end

-- Adds a QML module to the current target: QML/JS files, resources, and the qmldir packed
-- into the qrc. The qmldir is written next to the sources (the target dir), because the qml
-- rule aliases files relative to the target dir. Options:
--   uri         QML module uri, e.g. "LwpeGui.Theme"
--   dir         module dir, the files are relative to it (usually os.scriptdir())
--   files       QML/JS files relative to dir (default: every *.qml and *.js in dir)
--   resources   other files packed into the module, relative to dir
--   singletons  files declared as `singleton` in the qmldir
--   depends     QML modules listed as `depends` in the qmldir
function lwpe_gui_qml_add_module(opts)
    local files = qml_files(opts)
    add_rules("qt.qml", "qt.qml.resource", "lwpe_gui.qml.module")
    add_values("qt.qml.uri", opts.uri)
    add_values("qt.qml.version", QML_VERSION)
    add_values("lwpe_gui.qml.uri", opts.uri)
    for _, file in ipairs(files) do
        add_values("lwpe_gui.qml.file", file)
        add_files(path.join(opts.dir, file))
    end
    for _, file in ipairs(opts.singletons or {}) do
        add_values("lwpe_gui.qml.singleton", file)
    end
    for _, module in ipairs(opts.depends or {}) do
        add_values("lwpe_gui.qml.depends", module)
    end
    for _, resource in ipairs(opts.resources or {}) do
        add_files(path.join(opts.dir, resource), { rules = "qt.qml.resource" })
    end
end

-- Declares a static target for a QML module. Options as lwpe_gui_qml_add_module, plus:
--   name        target name, e.g. "lwpe_gui_theme"
--   deps        other targets the module links, e.g. "lwpe_gui_theme"
--   frameworks  Qt modules to link, e.g. "QtQuickControls2"
-- Consumers link it with lwpe_gui_link_whole().
function lwpe_gui_qml_module(opts)
    target(opts.name)
        set_kind("static")
        add_rules("qt.static")
        add_frameworks("QtQml", "QtQuick")
        for _, framework in ipairs(opts.frameworks or {}) do
            add_frameworks(framework)
        end
        for _, dep in ipairs(opts.deps or {}) do
            add_deps(dep, { public = true })
        end
        lwpe_gui_qml_add_module(opts)
end

-- Links targets whole, so the qrc initializer of each static module runs even when no symbol
-- of it is referenced (a plain static link drops it). Call in the consumer target.
function lwpe_gui_link_whole(...)
    local names = { ... }
    for _, name in ipairs(names) do
        add_deps(name, { public = true })
    end
    add_linkdirs("$(builddir)/$(plat)/$(arch)/$(mode)")
    add_links(table.unpack(names))
    add_linkgroups(table.unpack(table.join(names, { { whole = true } })))
end

-- Test target builder. Options:
--   name        target name, e.g. "home-unit"
--   kind        "test" (default) or "tool" (headless program, no add_tests)
--   files       sources; each gets the moc rule, except the unit main
--   headers     headers with Q_OBJECT that need moc
--   qml         true: the file has its own QUICK_TEST_MAIN, runs -input qmldir
--   qmldir      QML dir under the target dir (default "qml", "." = target dir)
--   deps        extra targets to link (lwpe_gui_core is always linked)
--   features    targets linked whole, e.g. LWPE_GUI_FEATURES.home
--   frameworks  extra Qt modules
--   includes    extra include dirs
--   defines     extra defines
--   runargs     explicit run args (tools)
--   version     true: define LWPE_GUI_APP_VERSION from VERSION
-- Tests always run headless: headless_env.cpp sets QT_QPA_PLATFORM before main().
-- Non-QML tests share one binary through test_main.h: the unit main runs every
-- registered class.
function lwpe_gui_test(opts)
    local kind = opts.kind or "test"
    target(opts.name)
        set_kind("binary")
        set_default(false)
        add_rules("qt.console")
        add_deps("lwpe_gui_core", { public = true })
        for _, dep in ipairs(opts.deps or {}) do
            add_deps(dep, { public = true })
        end
        add_includedirs(".", table.unpack(opts.includes or {}))
        for _, file in ipairs(opts.files) do
            add_files(path.join(os.scriptdir(), file), { rules = "qt.moc" })
        end
        for _, header in ipairs(opts.headers or {}) do
            add_headerfiles(path.join(os.scriptdir(), header))
        end
        add_files(path.join(os.projectdir(), HEADLESS_SOURCE))
        if not opts.qml and kind == "test" then
            add_files(path.join(os.projectdir(), UNIT_MAIN_SOURCE))
        end
        if #(opts.features or {}) > 0 then
            lwpe_gui_link_whole(table.unpack(opts.features))
        end
        if opts.version then
            add_rules("lwpe_gui.package.version")
        end
        add_frameworks(table.unpack(table.join(TEST_FRAMEWORKS, opts.frameworks or {})))
        if opts.qml then
            add_frameworks(table.unpack(QML_TEST_FRAMEWORKS))
        end
        for _, define in ipairs(opts.defines or {}) do
            add_defines(define)
        end
        if kind == "test" then
            local args = opts.runargs
            if opts.qml and not args then
                args = { "-input", path.join(os.scriptdir(), opts.qmldir or DEFAULT_QML_DIR) }
            end
            add_tests("default", { runargs = args })
        end
end

-- Checks the build tools (Qt SDK, moc, go, gtk and appindicator pkg-config files) when the project
-- is configured. Raises one error that lists every missing item.
target("lwpe-gui-build-deps")
    set_kind("phony")
    on_load(function ()
        import("lwpe_gui.deps").check_build()
    end)
