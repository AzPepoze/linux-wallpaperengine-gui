-- ============================
-- Config
-- ============================

local QT_UI_ENV = "LWPE_GUI_QT_UI"
local QML_ROOT = {"src", "frontend", "qml"}

-- ============================
-- Main logic
-- ============================

task("dev")
    set_menu({
        usage = "xmake dev",
        description = "Debug build of the app and the Go backend, then run the backend, which starts the app",
        options = {},
    })
    on_run(function ()
        local backend, app = import("dev_build", { rootdir = os.scriptdir() })()
        print("Running: " .. backend .. " with " .. QT_UI_ENV .. "=" .. app)
        os.execv(backend, {}, { envs = { [QT_UI_ENV] = app } })
    end)

task("dev-ui")
    set_menu({
        usage = "xmake dev-ui",
        description = "Debug build, run the backend without its UI, and run the app under qmlpreview (QML live reload)",
        options = {},
    })
    on_run(function ()
        import("detect.sdks.find_qt")
        import("core.base.process")

        local qt = assert(find_qt(nil), "Qt 6 SDK not found, set it with xmake f --qt=<Qt 6 dir>")
        local qmlpreview = path.join(qt.bindir, "qmlpreview")
        assert(os.isfile(qmlpreview), "qmlpreview not found in " .. qt.bindir)

        local backend, app = import("dev_build", { rootdir = os.scriptdir() })()
        local args = {}
        for _, qrc in ipairs(os.files(path.join(os.projectdir(), table.unpack(QML_ROOT), "**.qrc"))) do
            table.insert(args, "--resource")
            table.insert(args, qrc)
        end
        table.insert(args, app)

        print("Running: " .. backend .. " --minimized")
        local backend_proc = process.openv(backend, { "--minimized" })
        try
        {
            function ()
                print("Running: " .. qmlpreview .. " " .. table.concat(args, " "))
                os.execv(qmlpreview, args)
            end,
            finally
            {
                function ()
                    backend_proc:kill()
                    backend_proc:wait()
                    backend_proc:close()
                end
            }
        }
    end)
