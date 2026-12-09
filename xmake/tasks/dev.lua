-- ============================
-- Config
-- ============================

local APP_TARGET = "linux-wallpaperengine-gui-qt"
local BACKEND_DIR = {"src", "backend"}
local BACKEND_OUT = {"build", "dev", "wpe-backend"}
local QML_ROOT = {"src", "frontend", "qml"}

-- ============================
-- Main logic
-- ============================

task("dev")
    set_menu({
        usage = "xmake dev",
        description = "Debug build of the app and the Go backend, then run it under qmlpreview (QML hot reload)",
        options = {},
    })
    on_run(function ()
        import("detect.sdks.find_qt")

        local rootfile = path.join(os.projectdir(), "xmake.lua")
        local qt = assert(find_qt(nil), "Qt 6 SDK not found, set it with xmake f --qt=<Qt 6 dir>")
        local qmlpreview = path.join(qt.bindir, "qmlpreview")
        assert(os.isfile(qmlpreview), "qmlpreview not found in " .. qt.bindir)

        os.execv("xmake", { "f", "-F", rootfile, "-y", "-m", "debug" }, { curdir = os.projectdir() })
        os.execv("xmake", { "build", "-F", rootfile, APP_TARGET }, { curdir = os.projectdir() })

        local backend = path.join(os.projectdir(), table.unpack(BACKEND_OUT))
        os.mkdir(path.directory(backend))
        os.execv("go", { "build", "-o", backend, "." }, { curdir = path.join(os.projectdir(), table.unpack(BACKEND_DIR)) })
        print("Backend built: " .. backend .. " (start it before the app, it serves the socket the app connects to)")

        local app = path.join(os.projectdir(), "build", "linux", os.arch(), "debug", APP_TARGET)
        local qrcs = os.files(path.join(os.projectdir(), table.unpack(QML_ROOT), "**.qrc"))
        local args = {}
        for _, qrc in ipairs(qrcs) do
            table.insert(args, "--resource")
            table.insert(args, qrc)
        end
        table.insert(args, app)
        print("Running: " .. qmlpreview .. " " .. table.concat(args, " "))
        os.execv(qmlpreview, args)
    end)
