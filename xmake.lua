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

-- ============================
-- Tasks
-- ============================

-- Helpers live inside the factory: only the function passed to on_run gets
-- the sandbox env (try/catch/import); file-scope helpers do not.
-- "check" and "format" are builtin xmake plugin tasks and cannot be shadowed
-- by project tasks (builtin tasks win dispatch), hence checks/fmt here.
local function make_on_run(kind)
    return function ()
        local function backend_dir()
            return path.join(os.projectdir(), "src", "backend")
        end

        local function now()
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

        local function capture(program, args, opt)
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

        local function exec_status(program, args, opt)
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

        local function find_tool(name)
            import("lib.detect.find_program")
            return find_program(name)
        end

        local function status_of(code)
            if code == 0 then
                return "PASS"
            end
            return "FAIL"
        end

        local function run_step(results, name, fn)
            print("Running " .. name .. "...")
            local start = now()
            local status = fn()
            local duration = now() - start
            table.insert(results, { name = name, status = status, duration = duration })
            print(string.format("%s %s in %.2fs", status, name, duration))
            print("")
            return status
        end

        local function print_summary(results, start)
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

        local function gofmt_check()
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

        local function golangci_step()
            local lint = find_tool("golangci-lint")
            if not lint then
                print("golangci-lint not found, skipping")
                return "WARN"
            end
            return status_of(exec_status(lint, { "run" }, { curdir = backend_dir() }))
        end

        local function cpp_files()
            local files = {}
            for _, root in ipairs({ "src/qt", "prototype/qml" }) do
                for _, pattern in ipairs({ "**.cpp", "**.h", "**.hpp" }) do
                    for _, file in ipairs(os.files(path.join(os.projectdir(), root, pattern))) do
                        table.insert(files, file)
                    end
                end
            end
            table.sort(files)
            return files
        end

        local function run_qmllint()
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
        end

        if kind == "qmllint" then
            run_qmllint()
        elseif kind == "checks" then
            local option = import("core.base.option")
            local want_backend = option.get("backend")
            local want_qt = option.get("qt")
            if not want_backend and not want_qt then
                want_backend = true
                want_qt = true
            end

            local results = {}
            local start = now()
            print("=== Project Diagnostics ===\n")

            if want_backend then
                local dir = backend_dir()
                run_step(results, "Backend (Gofmt)", function () return gofmt_check() end)
                run_step(results, "Backend (Go Vet)", function ()
                    return status_of(exec_status("go", { "vet", "./..." }, { curdir = dir }))
                end)
                run_step(results, "Backend (Golangci-lint)", function () return golangci_step() end)
                run_step(results, "Backend (Go Test)", function ()
                    return status_of(exec_status("go", { "test", "./..." }, { curdir = dir }))
                end)
            end

            if want_qt then
                local root = os.projectdir()
                local rootfile = path.join(root, "xmake.lua")
                run_step(results, "Qt (xmake Configure)", function ()
                    return status_of(exec_status("xmake", { "f", "-F", rootfile, "-y", "-m", "release" }, { curdir = root }))
                end)
                run_step(results, "Qt (xmake Build)", function ()
                    return status_of(exec_status("xmake", { "build", "-F", rootfile }, { curdir = root }))
                end)
                run_step(results, "Qt (xmake Test)", function ()
                    os.setenv("QT_QPA_PLATFORM", "offscreen")
                    return status_of(exec_status("xmake", { "test", "-F", rootfile }, { curdir = root }))
                end)
            end

            local failed = print_summary(results, start)
            if failed > 0 then
                os.exit(1)
            end
        elseif kind == "lint" then
            local results = {}
            local start = now()
            print("=== Lint ===\n")

            local dir = backend_dir()
            run_step(results, "Backend (Gofmt)", function () return gofmt_check() end)
            run_step(results, "Backend (Go Vet)", function ()
                return status_of(exec_status("go", { "vet", "./..." }, { curdir = dir }))
            end)
            run_step(results, "Backend (Golangci-lint)", function () return golangci_step() end)
            run_step(results, "C++ (clang-format)", function ()
                local format = find_tool("clang-format")
                if not format then
                    print("clang-format not found, skipping")
                    return "WARN"
                end
                return status_of(exec_status(format, table.join({ "--dry-run", "--Werror" }, cpp_files())))
            end)
            run_step(results, "QML (qmllint)", function ()
                local status = "PASS"
                try {
                    function ()
                        run_qmllint()
                    end,
                    catch {
                        function (errors)
                            status = "FAIL"
                        end
                    }
                }
                return status
            end)

            local failed = print_summary(results, start)
            if failed > 0 then
                os.exit(1)
            end
        elseif kind == "fmt" then
            local results = {}
            local start = now()
            print("=== Format ===\n")

            run_step(results, "Backend (gofmt)", function ()
                local out = capture("gofmt", { "-l", "." }, { curdir = backend_dir() })
                if out and out:match("%S") then
                    print("Formatting:\n" .. out)
                end
                local files = os.files(path.join(backend_dir(), "**.go"))
                if #files == 0 then
                    return "PASS"
                end
                return status_of(exec_status("gofmt", table.join({ "-w" }, files)))
            end)
            run_step(results, "C++ (clang-format)", function ()
                local format = find_tool("clang-format")
                if not format then
                    print("clang-format not found, skipping")
                    return "WARN"
                end
                local files = cpp_files()
                print(string.format("Formatting %d C++ files", #files))
                return status_of(exec_status(format, table.join({ "-i" }, files)))
            end)
            -- qmlformat is intentionally not run: it reformats the whole QML tree
            -- (semicolons, import order) against the house QML style.
            print("QML formatting skipped (qmlformat not applied, see xmake.lua)")

            local failed = print_summary(results, start)
            if failed > 0 then
                os.exit(1)
            end
        end
    end
end

task("qmllint")
    set_menu({ usage = "xmake qmllint", description = "Run qmllint over the Qt QML sources", options = {} })
    on_run(make_on_run("qmllint"))

task("checks")
    set_menu({
        usage = "xmake checks [--backend] [--qt]",
        description = "Run backend and/or Qt checks (default: all)",
        options = {
            { nil, "backend", "k", nil, "Only run backend (Go) checks." },
            { nil, "qt", "k", nil, "Only run Qt checks." },
        },
    })
    on_run(make_on_run("checks"))

task("lint")
    set_menu({
        usage = "xmake lint",
        description = "Run gofmt, go vet, golangci-lint, clang-format and qmllint checks",
        options = {},
    })
    on_run(make_on_run("lint"))

task("fmt")
    set_menu({
        usage = "xmake fmt",
        description = "Format Go and C++ sources (QML excluded, see xmake.lua)",
        options = {},
    })
    on_run(make_on_run("fmt"))
