-- ============================
-- Config
-- ============================

local PROBE_TARGET = "app-probe"
local PROBE_OUT_PREFIX = {"build", "probe"}

-- ============================
-- Main logic
-- ============================

local function newest_probe_binary()
    local best = nil
    local best_mtime = -1
    for _, file in ipairs(os.files(path.join(os.projectdir(), "build", "**", PROBE_TARGET))) do
        local mtime = os.mtime(file)
        if mtime > best_mtime then
            best = file
            best_mtime = mtime
        end
    end
    return best
end

task("probe")
    set_menu({
        usage = "xmake probe <scenario> [args...]",
        description = "Build and run an offscreen UI probe scenario (wheel, resume, workshop, workshopgif, workshoppage, workshoppage-slow, workshopfirst, contextmenu, shimmer, sidebar-fade, viewswitch, hoverflash) against the real app",
        options = {
            { nil, "args", "vs", nil, "Scenario first, then binary args (wheel: scrollSpeed notches)." },
        },
    })
    on_run(function ()
        import("core.base.option")
        local steps = import("lwpe_gui.steps")

        local args = option.get("args") or {}
        assert(#args >= 1, "usage: xmake probe <scenario> [args...]  (scenarios: wheel, resume, workshop, workshopgif, workshoppage, workshoppage-slow, workshopfirst, contextmenu, shimmer, sidebar-fade, viewswitch, hoverflash)")
        local scenario = args[1]

        local rootfile = path.join(os.projectdir(), "xmake.lua")
        local total_start = steps.now()
        os.execv("xmake", { "f", "-F", rootfile, "-y" }, { curdir = os.projectdir() })
        local build_code = os.execv("xmake", { "build", "-F", rootfile, "-j3", PROBE_TARGET }, { curdir = os.projectdir() })
        assert(build_code == 0, "build of " .. PROBE_TARGET .. " failed")

        local binary = newest_probe_binary()
        assert(binary, PROBE_TARGET .. " binary not found under build/")
        local out_dir = path.join(os.projectdir(), table.unpack(PROBE_OUT_PREFIX))
        os.mkdir(path.join(out_dir, scenario))
        print("Running probe " .. scenario .. ": " .. binary .. " " .. table.concat(args, " "))
        local run_start = steps.now()
        local code = 0
        try {
            function ()
                code = os.execv(binary, args, { curdir = os.projectdir() })
            end,
            catch {
                function ()
                    code = 1
                end
            }
        }
        local run_seconds = steps.now() - run_start
        print(string.format("probe %s finished in %.2fs (total %.2fs), outputs in %s",
            scenario, run_seconds, steps.now() - total_start, path.join(out_dir, scenario)))
        os.exit(code or 0)
    end)
