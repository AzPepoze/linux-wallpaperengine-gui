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

-- Libraries each feature brings to a test target; domain tests combine them.
WPE_FEATURES = {
    controls = { "wpe_controls", "wpe_theme", "wpe_preview" },
    layout = { "wpe_layout" },
    wallpaper = { "wpe_features_wallpaper" },
    display = { "wpe_features_display" },
    filter = { "wpe_features_filter" },
    home = { "wpe_features_home" },
    logs = { "wpe_features_logs" },
    playlist = { "wpe_features_playlist" },
    settings = { "wpe_features_settings" },
    sidebar = { "wpe_features_sidebar" },
    workshop = { "wpe_workshop" },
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

-- ============================
-- Rules
-- ============================

-- Writes the qmldir of a QML module into the target dir when the target is configured.
-- The qmldir is packed into the module qrc, so it is added as a file of the target.
-- Values: wpe.qml.uri, wpe.qml.file, wpe.qml.singleton, wpe.qml.depends
rule("wpe.qml.module")
    on_config(function (target)
        local qmldir = path.join(target:scriptdir(), "qmldir")
        local text = qmldir_text(target:values("wpe.qml.uri"), list(target:values("wpe.qml.file")),
            list(target:values("wpe.qml.singleton")), list(target:values("wpe.qml.depends")))
        io.writefile(qmldir, text)
        target:add("files", qmldir, { rules = "qt.qml.resource" })
    end)

-- Adds WPE_APP_VERSION from VERSION at the project root. Read here because io is only
-- available inside rule callbacks.
rule("wpe.package.version")
    on_config(function (target)
        local text = io.readfile(path.join(os.projectdir(), "VERSION"))
        local version = assert(text:match("^%s*(%S+)%s*$"), "version not found in VERSION")
        target:add("defines", 'WPE_APP_VERSION="' .. version .. '"')
    end)

-- Writes <name>.qrc into the target dir when the target is configured. Values:
-- wpe.qrc.name, wpe.qrc.prefix, wpe.qrc.base, wpe.qrc.file (one alias per value)
rule("wpe.qrc")
    on_config(function (target)
        local qrc = path.join(target:scriptdir(), target:values("wpe.qrc.name") .. ".qrc")
        io.writefile(qrc, qrc_text(target:values("wpe.qrc.prefix"), target:values("wpe.qrc.base"),
            list(target:values("wpe.qrc.file"))))
        target:add("files", qrc)
    end)

-- ============================
-- Main logic
-- ============================

-- Adds the wpe.package.version rule to the current target (WPE_APP_VERSION from VERSION).
function wpe_add_package_version()
    add_rules("wpe.package.version")
end

-- Adds a generated qrc to the current target. The rcc name is the qrc basename, so
-- Q_INIT_RESOURCE(name) matches it. Options:
--   name    qrc basename, e.g. "steam_resources"
--   prefix  qresource prefix, e.g. "/steam"
--   base    directory the files are relative to (default: target dir)
--   files   files relative to base
function wpe_qrc_add(opts)
    add_rules("wpe.qrc")
    add_values("wpe.qrc.name", opts.name)
    add_values("wpe.qrc.prefix", opts.prefix)
    add_values("wpe.qrc.base", opts.base or os.scriptdir())
    for _, file in ipairs(opts.files) do
        add_values("wpe.qrc.file", file)
    end
end

-- Adds a QML module to the current target: QML/JS files, resources, and the qmldir packed
-- into the qrc. The qmldir is written next to the sources (the target dir), because the qml
-- rule aliases files relative to the target dir. Options:
--   uri         QML module uri, e.g. "Wpe.Theme"
--   dir         module dir, the files are relative to it (usually os.scriptdir())
--   files       QML/JS files relative to dir (default: every *.qml and *.js in dir)
--   resources   other files packed into the module, relative to dir
--   singletons  files declared as `singleton` in the qmldir
--   depends     QML modules listed as `depends` in the qmldir
function wpe_qml_add_module(opts)
    local files = qml_files(opts)
    add_rules("qt.qml", "qt.qml.resource", "wpe.qml.module")
    add_values("qt.qml.uri", opts.uri)
    add_values("qt.qml.version", QML_VERSION)
    add_values("wpe.qml.uri", opts.uri)
    for _, file in ipairs(files) do
        add_values("wpe.qml.file", file)
        add_files(path.join(opts.dir, file))
    end
    for _, file in ipairs(opts.singletons or {}) do
        add_values("wpe.qml.singleton", file)
    end
    for _, module in ipairs(opts.depends or {}) do
        add_values("wpe.qml.depends", module)
    end
    for _, resource in ipairs(opts.resources or {}) do
        add_files(path.join(opts.dir, resource), { rules = "qt.qml.resource" })
    end
end

-- Declares a static target for a QML module. Options as wpe_qml_add_module, plus:
--   name        target name, e.g. "wpe_theme"
--   deps        other targets the module links, e.g. "wpe_theme"
--   frameworks  Qt modules to link, e.g. "QtQuickControls2"
-- Consumers link it with wpe_link_whole().
function wpe_qml_module(opts)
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
        wpe_qml_add_module(opts)
end

-- Links targets whole, so the qrc initializer of each static module runs even when no symbol
-- of it is referenced (a plain static link drops it). Call in the consumer target.
function wpe_link_whole(...)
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
--   deps        extra targets to link (wpe_core is always linked)
--   features    targets linked whole, e.g. WPE_FEATURES.home
--   frameworks  extra Qt modules
--   includes    extra include dirs
--   defines     extra defines
--   runargs     explicit run args (tools)
--   version     true: define WPE_APP_VERSION from VERSION
-- Tests always run headless: headless_env.cpp sets QT_QPA_PLATFORM before main().
-- Non-QML tests share one binary through test_main.h: the unit main runs every
-- registered class.
function wpe_test(opts)
    local kind = opts.kind or "test"
    target(opts.name)
        set_kind("binary")
        add_rules("qt.console")
        add_deps("wpe_core", { public = true })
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
            wpe_link_whole(table.unpack(opts.features))
        end
        if opts.version then
            add_rules("wpe.package.version")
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
