-- ============================
-- Config
-- ============================

local BACKEND_SUBDIR = {"src", "backend"}
local CPP_ROOT = {"src", "frontend"}
local CPP_PATTERNS = {"**.cpp", "**.h", "**.hpp"}
local QML_ROOT = {"src", "frontend", "qml"}
local QML_IMPORT_DIR = {"build", "qml-import"}

-- ============================
-- Helpers
-- ============================

local function project_path(parts)
    return path.join(os.projectdir(), table.unpack(parts))
end

function backend_dir()
    return project_path(BACKEND_SUBDIR)
end

function now()
    local out, failed
    try {
        function ()
            out = os.iorunv("date", { "+%s.%N" })
        end,
        catch {
            function (errors)
                failed = true
            end
        }
    }
    if failed then
        return os.time()
    end
    return tonumber(out) or os.time()
end

function capture(program, args, opt)
    local out, failed = nil, false
    try {
        function ()
            out = os.iorunv(program, args, opt)
        end,
        catch {
            function (errors)
                failed = true
            end
        }
    }
    return out, failed
end

function exec_status(program, args, opt)
    local status = 0
    try {
        function ()
            os.execv(program, args, opt)
        end,
        catch {
            function (errors)
                status = 1
            end
        }
    }
    return status
end

function find_tool(name)
    import("lib.detect.find_program")
    return find_program(name)
end

function status_of(code)
    if code == 0 then
        return "PASS"
    end
    return "FAIL"
end

function run_step(results, name, fn)
    print("Running " .. name .. "...")
    local start = now()
    local status = fn()
    local duration = now() - start
    table.insert(results, { name = name, status = status, duration = duration })
    print(string.format("%s %s in %.2fs", status, name, duration))
    print("")
    return status
end

function print_summary(results, start)
    print("=== Summary ===")
    local failed = 0
    for _, r in ipairs(results) do
        print(string.format("%s | %-25s | %.2fs", r.status, r.name, r.duration))
        if r.status == "FAIL" then
            failed = failed + 1
        end
    end
    print(string.format("\nTotal duration: %.2fs", now() - start))
    if failed == 0 then
        print("\nALL SELECTED CHECKS PASSED")
    else
        print("\nSOME CHECKS FAILED")
    end
    return failed
end

function cpp_files()
    local files = {}
    for _, pattern in ipairs(CPP_PATTERNS) do
        for _, file in ipairs(os.files(path.join(project_path(CPP_ROOT), pattern))) do
            table.insert(files, file)
        end
    end
    table.sort(files)
    return files
end

function qml_import_dir()
    return project_path(QML_IMPORT_DIR)
end

-- ============================
-- Main logic
-- ============================

local function go_files()
    return os.files(path.join(backend_dir(), "**.go"))
end

function gofmt_check()
    local out, failed = capture("gofmt", { "-l", "." }, { curdir = backend_dir() })
    if failed then
        return "FAIL"
    end
    if out and out:match("%S") then
        print(out)
        return "FAIL"
    end
    return "PASS"
end

function gofmt_write()
    local out = capture("gofmt", { "-l", "." }, { curdir = backend_dir() })
    if out and out:match("%S") then
        print("Formatting:\n" .. out)
    end
    local files = go_files()
    if #files == 0 then
        return "PASS"
    end
    return status_of(exec_status("gofmt", table.join({ "-w" }, files)))
end

function go_vet()
    return status_of(exec_status("go", { "vet", "./..." }, { curdir = backend_dir() }))
end

function go_test()
    return status_of(exec_status("go", { "test", "./..." }, { curdir = backend_dir() }))
end

function golangci()
    local lint = find_tool("golangci-lint")
    if not lint then
        print("golangci-lint not found, skipping")
        return "WARN"
    end
    return status_of(exec_status(lint, { "run" }, { curdir = backend_dir() }))
end

function clang_format_check()
    local format = find_tool("clang-format")
    if not format then
        print("clang-format not found, skipping")
        return "WARN"
    end
    return status_of(exec_status(format, table.join({ "--dry-run", "--Werror" }, cpp_files())))
end

function clang_format_write()
    local format = find_tool("clang-format")
    if not format then
        print("clang-format not found, skipping")
        return "WARN"
    end
    local files = cpp_files()
    print(string.format("Formatting %d C++ files", #files))
    return status_of(exec_status(format, table.join({ "-i" }, files)))
end

function xmake_configure_release()
    local rootfile = path.join(os.projectdir(), "xmake.lua")
    return status_of(exec_status("xmake", { "f", "-F", rootfile, "-y", "-m", "release" }, { curdir = os.projectdir() }))
end

function xmake_build()
    local rootfile = path.join(os.projectdir(), "xmake.lua")
    return status_of(exec_status("xmake", { "build", "-F", rootfile }, { curdir = os.projectdir() }))
end

function xmake_test()
    local rootfile = path.join(os.projectdir(), "xmake.lua")
    return status_of(exec_status("xmake", { "test", "-F", rootfile }, { curdir = os.projectdir() }))
end

-- Links every QML module dir into build/qml-import so qmllint resolves imports.
function link_qml_imports()
    local qmlRoot = project_path(QML_ROOT)
    local importRoot = qml_import_dir()
    for _, qmldir in ipairs(os.files(path.join(qmlRoot, "**", "qmldir"))) do
        local uri = io.readfile(qmldir):match("module%s+(%S+)")
        local dir = path.join(importRoot, (uri:gsub("%.", "/")))
        os.mkdir(dir)
        os.cp(qmldir, path.join(dir, "qmldir"))
        local moduleDir = path.directory(qmldir)
        local linkable = table.join(os.files(path.join(moduleDir, "*.qml")), os.files(path.join(moduleDir, "*.js")), os.files(path.join(moduleDir, "*.qmltypes")))
        for _, file in ipairs(linkable) do
            local link = path.join(dir, path.filename(file))
            os.tryrm(link)
            os.ln(file, link)
        end
    end
    return importRoot
end

function qmllint()
    import("detect.sdks.find_qt")

    local importRoot = link_qml_imports()
    local qt = assert(find_qt(nil), "Qt 6 SDK not found, set it with xmake f --qt=<Qt 6 dir>")
    local args = { "--bare", "-I", importRoot, "-I", qt.qmldir }
    for _, file in ipairs(os.files(path.join(project_path(QML_ROOT), "**.qml"))) do
        table.insert(args, file)
    end
    os.execv(path.join(qt.bindir, "qmllint"), args)
end

function qmllint_status()
    local status = "PASS"
    try {
        function ()
            qmllint()
        end,
        catch {
            function (errors)
                status = "FAIL"
            end
        }
    }
    return status
end

-- id -> { title, run }. Tasks list ids; each step is defined once here.
local STEPS = {
    ["backend.gofmt"] = { title = "Backend (Gofmt)", run = gofmt_check },
    ["backend.gofmt-write"] = { title = "Backend (Gofmt)", run = gofmt_write },
    ["backend.vet"] = { title = "Backend (Go Vet)", run = go_vet },
    ["backend.golangci"] = { title = "Backend (Golangci-lint)", run = golangci },
    ["backend.test"] = { title = "Backend (Go Test)", run = go_test },
    ["cpp.clang-format"] = { title = "C++ (clang-format)", run = clang_format_check },
    ["cpp.clang-format-write"] = { title = "C++ (clang-format)", run = clang_format_write },
    ["qml.qmllint"] = { title = "QML (qmllint)", run = qmllint_status },
    ["qt.configure"] = { title = "Qt (xmake Configure)", run = xmake_configure_release },
    ["qt.build"] = { title = "Qt (xmake Build)", run = xmake_build },
    ["qt.test"] = { title = "Qt (xmake Test)", run = xmake_test },
}

function run_steps(title, ids)
    local results = {}
    local start = now()
    print("=== " .. title .. " ===\n")
    for _, id in ipairs(ids) do
        local step = assert(STEPS[id], "unknown step: " .. id)
        run_step(results, step.title, step.run)
    end
    local failed = print_summary(results, start)
    if failed > 0 then
        os.exit(1)
    end
end
