-- ============================
-- Config
-- ============================

local APP_TARGET = "linux-wallpaperengine-gui-qt"
local BACKEND_DIR = {"src", "backend"}
local BACKEND_OUT = {"build", "dev", "wpe-backend"}
local QT_UI_ENV = "LWEG_QT_UI"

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
        local rootfile = path.join(os.projectdir(), "xmake.lua")

        os.execv("xmake", { "f", "-F", rootfile, "-y", "-m", "debug" }, { curdir = os.projectdir() })
        os.execv("xmake", { "build", "-F", rootfile, APP_TARGET }, { curdir = os.projectdir() })

        local backend = path.join(os.projectdir(), table.unpack(BACKEND_OUT))
        os.mkdir(path.directory(backend))
        os.execv("go", { "build", "-o", backend, "." }, { curdir = path.join(os.projectdir(), table.unpack(BACKEND_DIR)) })
        local app = path.join(os.projectdir(), "build", "linux", os.arch(), "debug", APP_TARGET)
        print("Running: " .. backend .. " with " .. QT_UI_ENV .. "=" .. app)
        os.execv(backend, {}, { envs = { [QT_UI_ENV] = app } })
    end)
