import("core.project.config")

-- ============================
-- Config
-- ============================

local APP_TARGET = "linux-wallpaperengine-gui-qt"
local BACKEND_DIR = {"src", "backend"}
local BACKEND_OUT = {"build", "dev", "lwpe-gui-backend"}

-- ============================
-- Helpers
-- ============================

local function configureDebug(rootfile)
    if config.mode() == "debug" then
        return
    end
    os.execv("xmake", { "f", "-F", rootfile, "-y", "-m", "debug" }, { curdir = os.projectdir() })
end

-- ============================
-- Entry point
-- ============================

function main()
    local rootfile = path.join(os.projectdir(), "xmake.lua")
    config.load()
    configureDebug(rootfile)
    os.execv("xmake", { "build", "-F", rootfile, APP_TARGET }, { curdir = os.projectdir() })

    local backend = path.join(os.projectdir(), table.unpack(BACKEND_OUT))
    os.mkdir(path.directory(backend))
    os.execv("go", { "build", "-o", backend, "." }, { curdir = path.join(os.projectdir(), table.unpack(BACKEND_DIR)) })
    local app = path.join(os.projectdir(), "build", "linux", os.arch(), "debug", APP_TARGET)
    return backend, app
end
