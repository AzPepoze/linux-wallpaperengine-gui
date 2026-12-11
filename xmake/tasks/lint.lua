-- ============================
-- Config
-- ============================

local LINT_STEPS = {
    "backend.gofmt",
    "backend.vet",
    "backend.golangci",
    "cpp.clang-format",
    "qml.qmllint",
}

-- ============================
-- Main logic
-- ============================

task("lint")
    set_menu({
        usage = "xmake lint",
        description = "Run gofmt, go vet, golangci-lint, clang-format and qmllint checks",
        options = {},
    })
    on_run(function ()
        import("lwpe_gui.steps").run_steps("Lint", LINT_STEPS)
    end)
