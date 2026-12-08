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
	qtCoreSoname  = "libQt6Core.so.6"
	engineCommand = "linux-wallpaperengine"
)

var qtModuleSonames = []string{
	qtCoreSoname,
	"libQt6Quick.so.6",
	"libQt6Qml.so.6",
	"libQt6QuickControls2.so.6",
	"libQt6Network.so.6",
}

var libraryDirs = []string{
	"/usr/lib",
	"/usr/lib64",
	"/usr/lib/x86_64-linux-gnu",
	"/usr/lib/aarch64-linux-gnu",
	"/usr/local/lib",
}

var qtCoreVersionPattern = regexp.MustCompile(`^libQt6Core\.so\.(\d+(?:\.\d+)+)$`)

// DefaultDeps reads the real system: ldconfig cache, library dirs, PATH and the file system.
func DefaultDeps() Deps {
	return Deps{
		Ldconfig:     readLdconfig,
		LibraryDirs:  libraryDirs,
		Glob:         filepath.Glob,
		EvalSymlinks: filepath.EvalSymlinks,
		LookPath:     exec.LookPath,
		Stat:         os.Stat,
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
	Ldconfig     func() ([]byte, error)
	LibraryDirs  []string
	Glob         func(pattern string) ([]string, error)
	EvalSymlinks func(path string) (string, error)
	LookPath     func(name string) (string, error)
	Stat         func(path string) (fs.FileInfo, error)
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
			lines = append(lines, "  "+problem.Hint)
		}
	}
	return strings.Join(lines, "\n")
}

func libraryDirList() string {
	return strings.Join(libraryDirs, ", ")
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

// QtProblems checks the Qt 6 libraries the Qt UI needs.
func (checker *Checker) QtProblems() []Problem {
	corePaths := checker.locate(qtCoreSoname)
	if len(corePaths) == 0 {
		return []Problem{{
			Kind:    KindQt,
			Message: fmt.Sprintf("Qt 6 not found (%s not in ldconfig cache or %s)", qtCoreSoname, libraryDirList()),
			Hint:    fmt.Sprintf("Install Qt %s or newer.", minQtVersion),
		}}
	}

	var problems []Problem
	version := checker.qtVersion(corePaths)
	switch {
	case version == "":
		problems = append(problems, Problem{
			Kind:    KindQt,
			Message: fmt.Sprintf("Qt 6 found, but its version could not be read from %s", qtCoreSoname),
			Hint:    fmt.Sprintf("Install Qt %s or newer.", minQtVersion),
		})
	case !versionAtLeast(version, minQtVersion):
		problems = append(problems, Problem{
			Kind:    KindQt,
			Message: fmt.Sprintf("Qt %s found, %s or newer needed", version, minQtVersion),
			Hint:    fmt.Sprintf("Install Qt %s or newer.", minQtVersion),
		})
	}

	var missing []string
	for _, soname := range qtModuleSonames {
		if len(checker.locate(soname)) == 0 {
			missing = append(missing, soname)
		}
	}
	if len(missing) > 0 {
		problems = append(problems, Problem{
			Kind:    KindQt,
			Message: "Qt modules not found: " + strings.Join(missing, ", "),
			Hint:    "Install the Qt 6 Quick, QML, QuickControls2 and Network modules.",
		})
	}
	return problems
}

// engineProblems checks the linux-wallpaperengine binary. A custom location replaces the PATH lookup, as at runtime.
func (checker *Checker) engineProblems(custom string) []Problem {
	hint := "Install linux-wallpaperengine or set its location in the config."
	if strings.TrimSpace(custom) != "" {
		if _, err := checker.deps.Stat(custom); err != nil {
			return []Problem{{
				Kind:    KindEngine,
				Message: fmt.Sprintf("%s not found (looked in: %s)", engineCommand, custom),
				Hint:    hint,
			}}
		}
		return nil
	}
	if _, err := checker.deps.LookPath(engineCommand); err != nil {
		return []Problem{{
			Kind:    KindEngine,
			Message: fmt.Sprintf("%s not found (looked in: PATH)", engineCommand),
			Hint:    hint,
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
