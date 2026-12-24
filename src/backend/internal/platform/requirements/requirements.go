package requirements

import (
	"fmt"
	"io/fs"
	"os"
	"os/exec"
	"path/filepath"
	"regexp"
	"strconv"
	"strings"
)

// ============================
// Config
// ============================

const (
	KindQt              = "qt"
	KindEngine          = "engine"
	KindWorkshop        = "workshop"
	KindWallpaperEngine = "wallpaperEngine"

	minQtVersion  = "6.5"
	engineCommand = "linux-wallpaperengine"
	engineHint    = `This app needs it to draw wallpapers. Install one of these, then start the app again:

AzPepoze's version (by the same dev as this app, newer, still missing some features):
https://github.com/AzPepoze/linux-wallpaperengine

Almamu's version (the original):
https://github.com/Almamu/linux-wallpaperengine

Already have it? Set its location in the config.`

	qtCoreID    = "qt-core"
	qtWaylandID = "qt-wayland"
	waylandType = "wayland"

	// The AppImage and tarball builds put this file next to the program and ship their own Qt.
	bundledQtMarker = "qt.conf"
)

// qtModuleIDs are the Qt libraries the Qt window must load, besides Core (rows of deps.tsv).
var qtModuleIDs = []string{"qt-quick", "qt-qml", "qt-quickcontrols2", "qt-network"}

var libraryDirs = []string{
	"/usr/lib",
	"/usr/lib64",
	"/usr/lib/x86_64-linux-gnu",
	"/usr/lib/aarch64-linux-gnu",
	"/usr/local/lib",
}

var qtPluginRoots = []string{
	"/usr/lib/qt6/plugins",
	"/usr/lib64/qt6/plugins",
	"/usr/lib/x86_64-linux-gnu/qt6/plugins",
}

var qmlRoots = []string{
	"/usr/lib/qt6/qml",
	"/usr/lib64/qt6/qml",
	"/usr/lib/x86_64-linux-gnu/qt6/qml",
}

var qtCoreVersionPattern = regexp.MustCompile(`^libQt6Core\.so\.(\d+(?:\.\d+)+)$`)

// DefaultDeps reads the real system: ldconfig cache, library dirs, PATH, environment, os-release and the file system.
func DefaultDeps() Deps {
	return Deps{
		Ldconfig:      readLdconfig,
		LibraryDirs:   libraryDirs,
		QtPluginRoots: qtPluginRoots,
		QMLRoots:      qmlRoots,
		Glob:          filepath.Glob,
		EvalSymlinks:  filepath.EvalSymlinks,
		LookPath:      exec.LookPath,
		Stat:          os.Stat,
		Getenv:        os.Getenv,
		Executable:    os.Executable,
		OSRelease:     func() ([]byte, error) { return os.ReadFile("/etc/os-release") },
	}
}

// ============================
// Types
// ============================

// Problem is one missing or wrong requirement. Message states the fact; Hint is an optional suggestion.
type Problem struct {
	Kind    string `json:"kind"`
	Message string `json:"message"`
	Hint    string `json:"hint,omitempty"`
}

// Input holds the paths from config. Workshop and WallpaperEngine are the resolved directories (empty when unknown).
type Input struct {
	CustomExecutable string
	Workshop         string
	WallpaperEngine  string
}

// Deps holds every outside effect the checks use, so tests can replace them.
type Deps struct {
	Ldconfig      func() ([]byte, error)
	LibraryDirs   []string
	QtPluginRoots []string
	QMLRoots      []string
	Glob          func(pattern string) ([]string, error)
	EvalSymlinks  func(path string) (string, error)
	LookPath      func(name string) (string, error)
	Stat          func(path string) (fs.FileInfo, error)
	Getenv        func(name string) string
	Executable    func() (string, error)
	OSRelease     func() ([]byte, error)
}

type Checker struct {
	deps Deps
}

func NewChecker(deps Deps) *Checker {
	return &Checker{deps: deps}
}

// ============================
// Helpers
// ============================

func readLdconfig() ([]byte, error) {
	return exec.Command("ldconfig", "-p").Output()
}

// locate returns every path that provides the soname: ldconfig cache entries first, then files in the library dirs.
func (checker *Checker) bundlesQt() bool {
	executable, err := checker.deps.Executable()
	if err != nil {
		return false
	}
	_, err = checker.deps.Stat(filepath.Join(filepath.Dir(executable), bundledQtMarker))
	return err == nil
}

func (checker *Checker) locate(soname string) []string {
	var found []string
	if output, err := checker.deps.Ldconfig(); err == nil {
		found = append(found, ldconfigPaths(string(output), soname)...)
	}
	for _, dir := range checker.deps.LibraryDirs {
		matches, err := checker.deps.Glob(filepath.Join(dir, soname+"*"))
		if err == nil {
			found = append(found, matches...)
		}
	}
	return found
}

// ldconfigPaths parses lines like "libQt6Core.so.6 (libc6,x86-64) => /usr/lib/libQt6Core.so.6".
func ldconfigPaths(output, soname string) []string {
	var paths []string
	for _, line := range strings.Split(output, "\n") {
		name, path, found := strings.Cut(strings.TrimSpace(line), " => ")
		if !found {
			continue
		}
		if fields := strings.Fields(name); len(fields) > 0 && fields[0] == soname {
			paths = append(paths, strings.TrimSpace(path))
		}
	}
	return paths
}

// anyRootHas reports whether the path, relative to one of the roots, exists.
func (checker *Checker) anyRootHas(roots []string, relative string) bool {
	for _, root := range roots {
		if _, err := checker.deps.Stat(filepath.Join(root, relative)); err == nil {
			return true
		}
	}
	return false
}

// family returns the distro family from os-release, or "" when it cannot be read or is unknown.
func (checker *Checker) family() string {
	content, err := checker.deps.OSRelease()
	if err != nil {
		return ""
	}
	return DetectFamily(string(content))
}

func (checker *Checker) waylandSession() bool {
	return checker.deps.Getenv("XDG_SESSION_TYPE") == waylandType || checker.deps.Getenv("WAYLAND_DISPLAY") != ""
}

// qtVersion reads the version from the real file name behind a libQt6Core.so.6 path, e.g. 6.12.1.
func (checker *Checker) qtVersion(candidates []string) string {
	for _, candidate := range candidates {
		resolved, err := checker.deps.EvalSymlinks(candidate)
		if err != nil {
			resolved = candidate
		}
		match := qtCoreVersionPattern.FindStringSubmatch(filepath.Base(resolved))
		if match != nil {
			return match[1]
		}
	}
	return ""
}

// versionAtLeast compares dotted numbers part by part, e.g. "6.4.2" against "6.5".
func versionAtLeast(version, minimum string) bool {
	have := versionParts(version)
	want := versionParts(minimum)
	for index := range want {
		if index >= len(have) {
			return false
		}
		if have[index] != want[index] {
			return have[index] > want[index]
		}
	}
	return true
}

func versionParts(version string) []int {
	var parts []int
	for _, field := range strings.Split(version, ".") {
		number, _ := strconv.Atoi(field)
		parts = append(parts, number)
	}
	return parts
}

// Summary lists the problems one per line, with the hint under each one.
func Summary(problems []Problem) string {
	lines := make([]string, 0, len(problems))
	for _, problem := range problems {
		lines = append(lines, "- "+problem.Message)
		if problem.Hint != "" {
			for _, hintLine := range strings.Split(problem.Hint, "\n") {
				lines = append(lines, "  "+hintLine)
			}
		}
	}
	return strings.Join(lines, "\n")
}

// ============================
// Main logic
// ============================

// Check runs every startup requirement and returns the problems in a fixed order.
func (checker *Checker) Check(input Input) []Problem {
	var problems []Problem
	problems = append(problems, checker.QtProblems()...)
	problems = append(problems, checker.engineProblems(input.CustomExecutable)...)
	problems = append(problems, dirProblem(KindWorkshop, "Workshop directory", input.Workshop, checker.deps.Stat)...)
	problems = append(problems, dirProblem(KindWallpaperEngine, "Wallpaper Engine directory", input.WallpaperEngine, checker.deps.Stat)...)
	return problems
}

// QtProblems checks the Qt 6 libraries, plugins and QML modules the Qt UI needs.
func (checker *Checker) QtProblems() []Problem {
	if checker.bundlesQt() {
		return nil
	}

	family := checker.family()
	core := depByID(qtCoreID)
	corePaths := checker.locate(core.Probe)
	if len(corePaths) == 0 {
		return []Problem{missingProblem(KindQt, core, family)}
	}

	var problems []Problem
	version := checker.qtVersion(corePaths)
	switch {
	case version == "":
		problems = append(problems, Problem{
			Kind:    KindQt,
			Message: fmt.Sprintf("Qt 6 found, but its version could not be read from %s", core.Probe),
			Hint:    installHint(core, family),
		})
	case !versionAtLeast(version, minQtVersion):
		problems = append(problems, Problem{
			Kind:    KindQt,
			Message: fmt.Sprintf("Qt %s found, %s or newer needed", version, minQtVersion),
			Hint:    installHint(core, family),
		})
	}

	for _, id := range qtModuleIDs {
		module := depByID(id)
		if len(checker.locate(module.Probe)) == 0 {
			problems = append(problems, missingProblem(KindQt, module, family))
		}
	}
	problems = append(problems, checker.pluginProblems(family)...)
	problems = append(problems, checker.qmlProblems(family)...)
	return problems
}

// pluginProblems checks the Qt image format, SVG and (on Wayland) window plugins.
func (checker *Checker) pluginProblems(family string) []Problem {
	var problems []Problem
	for _, plugin := range depsOfKind(kindQtPlugin) {
		if plugin.ID == qtWaylandID && !checker.waylandSession() {
			continue
		}
		if !checker.anyRootHas(checker.deps.QtPluginRoots, plugin.Probe) {
			problems = append(problems, missingProblem(KindQt, plugin, family))
		}
	}
	return problems
}

// qmlProblems checks that every QML module directory exists under a QML root.
func (checker *Checker) qmlProblems(family string) []Problem {
	var problems []Problem
	for _, module := range depsOfKind(kindQML) {
		if !checker.anyRootHas(checker.deps.QMLRoots, module.Probe) {
			problems = append(problems, missingProblem(KindQt, module, family))
		}
	}
	return problems
}

// engineProblems checks the linux-wallpaperengine binary. A custom location replaces the PATH lookup, as at runtime.
func (checker *Checker) engineProblems(custom string) []Problem {
	if strings.TrimSpace(custom) != "" {
		if _, err := checker.deps.Stat(custom); err != nil {
			return []Problem{{
				Kind:    KindEngine,
				Message: fmt.Sprintf("%s not found (looked in: %s)", engineCommand, custom),
				Hint:    engineHint,
			}}
		}
		return nil
	}
	if _, err := checker.deps.LookPath(engineCommand); err != nil {
		return []Problem{{
			Kind:    KindEngine,
			Message: fmt.Sprintf("%s not found (looked in: PATH)", engineCommand),
			Hint:    engineHint,
		}}
	}
	return nil
}

func dirProblem(kind, label, dir string, stat func(string) (fs.FileInfo, error)) []Problem {
	if dir == "" {
		return []Problem{{
			Kind:    kind,
			Message: label + " not set and not detected",
			Hint:    "Set the Steam library paths in the config or install Wallpaper Engine through Steam.",
		}}
	}
	if info, err := stat(dir); err != nil || !info.IsDir() {
		return []Problem{{
			Kind:    kind,
			Message: fmt.Sprintf("%s not found: %s", label, dir),
			Hint:    "Check the path in the config.",
		}}
	}
	return nil
}
