-- ============================
-- Config
-- ============================

local BACKEND_STEPS = { "backend.gofmt", "backend.vet", "backend.golangci", "backend.test" }
local QT_STEPS = { "qt.configure", "qt.build", "qt.test" }

-- ============================
-- Main logic
-- ============================

task("checks")
    set_menu({
        usage = "xmake checks [--backend] [--qt]",
        description = "Run backend and/or Qt checks (default: all)",
        options = {
            { nil, "backend", "k", nil, "Only run backend (Go) checks." },
            { nil, "qt", "k", nil, "Only run Qt checks." },
        },
    })
    on_run(function ()
        import("core.base.option")
        local steps = import("lwpe_gui.steps")
        local want_backend = option.get("backend")
        local want_qt = option.get("qt")
        if not want_backend and not want_qt then
            want_backend = true
            want_qt = true
        end
        local ids = {}
        if want_backend then
            table.join2(ids, BACKEND_STEPS)
        end
        if want_qt then
            table.join2(ids, QT_STEPS)
        end
        steps.run_steps("Project Diagnostics", ids)
    end)
