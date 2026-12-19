-- Build-time check of the tools the build needs. Reads the build rows of the same deps.tsv the
-- Go backend and the launcher read, so package names live in one place.

-- ============================
-- Config
-- ============================

local DEPS_FILE = "src/backend/internal/platform/requirements/deps.tsv"
local OS_RELEASE_FILE = "/etc/os-release"
local MIN_QT_VERSION = "6.5"
local QT_DEV_ID = "qt6-dev"
local PKG_CONFIG_IDS = { ["gtk-dev"] = true, ["appindicator-dev"] = true }
local MISSING_PREFIX = "Missing: "
local INSTALL_PREFIX = "Install: "

local FAMILY_LABELS = {
    { family = "arch", label = "Arch:" },
    { family = "debian", label = "Debian/Ubuntu:" },
    { family = "fedora", label = "Fedora:" },
    { family = "opensuse", label = "openSUSE:" },
}

local FAMILY_WORDS = {
    { family = "arch", words = { "arch", "cachyos", "manjaro", "endeavouros" } },
    { family = "debian", words = { "debian", "ubuntu" } },
    { family = "fedora", words = { "fedora", "rhel" } },
}

-- ============================
-- Helpers
-- ============================

local function split_tabs(line)
    local fields = {}
    for field in (line .. "\t"):gmatch("([^\t]*)\t") do
        table.insert(fields, field)
    end
    return fields
end

local function build_row(fields)
    return {
        id = fields[1],
        probe = fields[3],
        needed_for = fields[4],
        packages = { arch = fields[6], debian = fields[7], fedora = fields[8], opensuse = fields[9] },
    }
end

-- Build rows of deps.tsv, in table order. The first line is the header.
local function build_rows()
    local rows = {}
    local lines = io.readfile(path.join(os.projectdir(), DEPS_FILE)):split("\n")
    for index = 2, #lines do
        local fields = split_tabs(lines[index])
        if fields[2] == "build" then
            table.insert(rows, build_row(fields))
        end
    end
    return rows
end

local function parse_os_release(text)
    local values = {}
    for line in text:gmatch("[^\n]+") do
        local key, value = line:match("^([%w_]+)=(.*)$")
        if key then
            values[key] = value:gsub("^[\"']", ""):gsub("[\"']$", "")
        end
    end
    return values
end

local function family_of_word(word)
    if word == "suse" or word:startswith("opensuse") then
        return "opensuse"
    end
    for _, entry in ipairs(FAMILY_WORDS) do
        if table.contains(entry.words, word) then
            return entry.family
        end
    end
    return nil
end

-- Family from ID, then from each ID_LIKE word. nil when the distro is unknown.
local function detect_family()
    if not os.isfile(OS_RELEASE_FILE) then
        return nil
    end
    local values = parse_os_release(io.readfile(OS_RELEASE_FILE))
    local words = { values.ID or "" }
    for word in (values.ID_LIKE or ""):gmatch("%S+") do
        table.insert(words, word)
    end
    for _, word in ipairs(words) do
        local family = family_of_word(word)
        if family then
            return family
        end
    end
    return nil
end

local function install_lines(dep, family)
    if family then
        return { INSTALL_PREFIX .. dep.packages[family] }
    end
    local lines = {}
    for _, entry in ipairs(FAMILY_LABELS) do
        table.insert(lines, entry.label .. " " .. dep.packages[entry.family])
    end
    return lines
end

local function version_parts(version)
    local parts = {}
    for field in version:gmatch("%d+") do
        table.insert(parts, tonumber(field))
    end
    return parts
end

local function version_at_least(version, minimum)
    local have = version_parts(version)
    local want = version_parts(minimum)
    for index, number in ipairs(want) do
        if (have[index] or 0) ~= number then
            return (have[index] or 0) > number
        end
    end
    return true
end

local function find_moc(sdk)
    -- Debian and Ubuntu put moc in libexec, not bin.
    local candidates = { path.join(sdk, "bin", "moc"), path.join(sdk, "libexec", "moc"), path.join(sdk, "moc") }
    for _, candidate in ipairs(candidates) do
        if os.isexec(candidate) then
            return candidate
        end
    end
    return nil
end

-- Qt version from the SDK's own qmake6 or qtpaths6, or nil when neither can be run.
-- Debian and Ubuntu ship qtpaths6 with the dev tools but qmake6 in a separate package.
local function qt_version(sdk)
    local queries = {
        { tool = path.join(sdk, "bin", "qmake6"), args = { "-query", "QT_VERSION" } },
        { tool = path.join(sdk, "bin", "qtpaths6"), args = { "--qt-query", "QT_VERSION" } },
    }
    for _, query in ipairs(queries) do
        if os.isexec(query.tool) then
            local output = os.iorunv(query.tool, query.args)
            if output then
                return output:trim()
            end
        end
    end
    return nil
end

-- True when an executable with this name is in one of the PATH dirs.
local function on_path(name)
    for dir in (os.getenv("PATH") or ""):gmatch("[^:]+") do
        if os.isexec(path.join(dir, name)) then
            return true
        end
    end
    return false
end

local function pkg_config_exists(name)
    local ok = try { function ()
        os.iorunv("pkg-config", { "--exists", name })
        return true
    end }
    return ok == true
end

-- ============================
-- Main logic
-- ============================

-- Returns true when the row is satisfied. Otherwise returns false and an optional first line
-- (a version problem); nil means the row is simply missing.
local function check_qt_sdk(sdk)
    if not sdk or not find_moc(sdk) then
        return false
    end
    local version = qt_version(sdk)
    if not version then
        return false, "Qt 6 found, but its version could not be read from qmake6 or qtpaths6"
    end
    if not version_at_least(version, MIN_QT_VERSION) then
        return false, "Qt " .. version .. " found, " .. MIN_QT_VERSION .. " or newer needed"
    end
    return true
end

local function check_row(dep, sdk)
    if dep.id == QT_DEV_ID then
        return check_qt_sdk(sdk)
    end
    if PKG_CONFIG_IDS[dep.id] then
        return pkg_config_exists(dep.probe)
    end
    return on_path(dep.probe)
end

local function problem_lines(dep, family, detail)
    local lines = { detail or (MISSING_PREFIX .. dep.needed_for .. " (" .. dep.probe .. ")") }
    table.join2(lines, install_lines(dep, family))
    return lines
end

-- Raises one error that lists every missing build dependency. Called from the build dependency
-- target and from the Qt rules, so a Qt target never configures without its tools.
function check_build()
    local family = detect_family()
    local sdk = get_config("qt")
    local lines = {}
    for _, dep in ipairs(build_rows()) do
        local ok, detail = check_row(dep, sdk)
        if not ok then
            table.join2(lines, problem_lines(dep, family, detail))
        end
    end
    if #lines > 0 then
        raise(table.concat(lines, "\n"))
    end
end
