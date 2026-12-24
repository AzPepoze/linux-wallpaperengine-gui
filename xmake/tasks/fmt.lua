-- ============================
-- Config
-- ============================

local FORMAT_STEPS = { "backend.gofmt-write", "cpp.clang-format-write" }

-- ============================
-- Main logic
-- ============================

task("fmt")
    set_menu({
        usage = "xmake fmt",
        description = "Format Go and C++ sources (QML excluded, see xmake/tasks/fmt.lua)",
        options = {},
    })
    on_run(function ()
        import("lwpe_gui.steps").run_steps("Format", FORMAT_STEPS)
        print("QML formatting skipped (qmlformat is not applied: it reformats the whole QML tree)")
    end)
