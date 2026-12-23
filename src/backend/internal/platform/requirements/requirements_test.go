package requirements

import (
	"errors"
	"io/fs"
	"os"
	"reflect"
	"testing"
	"time"
)

// ============================
// Helpers
// ============================

type fakeDir struct{ name string }

func (dir fakeDir) Name() string       { return dir.name }
func (dir fakeDir) Size() int64        { return 0 }
func (dir fakeDir) Mode() fs.FileMode  { return fs.ModeDir }
func (dir fakeDir) ModTime() time.Time { return time.Time{} }
func (dir fakeDir) IsDir() bool        { return true }
func (dir fakeDir) Sys() any           { return nil }

type fakeFile struct{ fakeDir }

func (file fakeFile) IsDir() bool { return false }

type fakeSystem struct {
	ldconfig    string
	env         map[string]string
	osRelease   string
	resolved    map[string]string
	existing    map[string]bool
	directories map[string]bool
	binaries    map[string]bool
}

func (system fakeSystem) deps() Deps {
	return Deps{
		Ldconfig:      func() ([]byte, error) { return []byte(system.ldconfig), nil },
		LibraryDirs:   nil,
		QtPluginRoots: []string{"/qt/plugins"},
		QMLRoots:      []string{"/qt/qml"},
		Getenv:        func(name string) string { return system.env[name] },
		Executable:    func() (string, error) { return "/app/bin/gui", nil },
		OSRelease:     func() ([]byte, error) { return []byte(system.osRelease), nil },
		Glob:          func(string) ([]string, error) { return nil, nil },
		EvalSymlinks: func(path string) (string, error) {
			if target, ok := system.resolved[path]; ok {
				return target, nil
			}
			return "", errors.New("no link")
		},
		LookPath: func(name string) (string, error) {
			if system.binaries[name] {
				return "/usr/bin/" + name, nil
			}
			return "", errors.New("not found")
		},
		Stat: func(path string) (fs.FileInfo, error) {
			if system.directories[path] {
				return fakeDir{name: path}, nil
			}
			if system.existing[path] {
				return fakeFile{fakeDir{name: path}}, nil
			}
			return nil, os.ErrNotExist
		},
	}
}

func qtLdconfig(coreVersion string, modules ...string) string {
	output := "\tlibQt6Core.so.6 (libc6,x86-64) => /usr/lib/libQt6Core.so.6\n"
	for _, module := range modules {
		output += "\t" + module + " (libc6,x86-64) => /usr/lib/" + module + "\n"
	}
	return output
}

func allQtModules() []string {
	return []string{
		"libQt6Quick.so.6",
		"libQt6Qml.so.6",
		"libQt6QuickControls2.so.6",
		"libQt6Network.so.6",
	}
}

func healthySystem() fakeSystem {
	return fakeSystem{
		ldconfig:  qtLdconfig("6.12.1", allQtModules()...),
		resolved:  map[string]string{"/usr/lib/libQt6Core.so.6": "/usr/lib/libQt6Core.so.6.12.1"},
		env:       map[string]string{},
		osRelease: "ID=arch\n",
		existing: map[string]bool{
			"/games/engine":                       true,
			"/qt/plugins/imageformats/libqgif.so": true,
			"/qt/plugins/imageformats/libqsvg.so": true,
		},
		directories: map[string]bool{
			"/games/workshop":           true,
			"/games/wallpaper_engine":   true,
			"/qt/qml/QtCore":            true,
			"/qt/qml/QtQuick":           true,
			"/qt/qml/QtQuick/Controls":  true,
			"/qt/qml/QtQuick/Dialogs":   true,
			"/qt/qml/QtQuick/Effects":   true,
			"/qt/qml/QtQuick/Layouts":   true,
			"/qt/qml/QtQuick/Shapes":    true,
			"/qt/qml/QtQuick/Templates": true,
			"/qt/qml/QtQuick/Window":    true,
		},
		binaries: map[string]bool{"linux-wallpaperengine": true},
	}
}

// ============================
// Main logic tests
// ============================

func TestCheck(t *testing.T) {
	healthyInput := Input{Workshop: "/games/workshop", WallpaperEngine: "/games/wallpaper_engine"}

	tests := []struct {
		name     string
		system   func() fakeSystem
		input    Input
		messages []string
	}{
		{
			name:   "everything found and new enough",
			system: healthySystem,
			input:  healthyInput,
		},
		{
			name: "qt core missing",
			system: func() fakeSystem {
				system := healthySystem()
				system.ldconfig = ""
				system.resolved = map[string]string{}
				return system
			},
			input: healthyInput,
			messages: []string{
				"Missing: Qt 6 Core library (libQt6Core.so.6)",
			},
		},
		{
			name: "qt too old",
			system: func() fakeSystem {
				system := healthySystem()
				system.resolved["/usr/lib/libQt6Core.so.6"] = "/usr/lib/libQt6Core.so.6.4.2"
				return system
			},
			input:    healthyInput,
			messages: []string{"Qt 6.4.2 found, 6.5 or newer needed"},
		},
		{
			name: "qt exactly minimum",
			system: func() fakeSystem {
				system := healthySystem()
				system.resolved["/usr/lib/libQt6Core.so.6"] = "/usr/lib/libQt6Core.so.6.5"
				return system
			},
			input: healthyInput,
		},
		{
			name: "qt version unreadable",
			system: func() fakeSystem {
				system := healthySystem()
				system.resolved = map[string]string{}
				return system
			},
			input:    healthyInput,
			messages: []string{"Qt 6 found, but its version could not be read from libQt6Core.so.6"},
		},
		{
			name: "qt modules missing",
			system: func() fakeSystem {
				system := healthySystem()
				system.ldconfig = qtLdconfig("6.12.1", "libQt6Quick.so.6", "libQt6Qml.so.6", "libQt6QuickControls2.so.6")
				return system
			},
			input:    healthyInput,
			messages: []string{"Missing: Qt 6 Network library (libQt6Network.so.6)"},
		},
		{
			name: "custom engine missing",
			system: func() fakeSystem {
				system := healthySystem()
				delete(system.existing, "/games/engine")
				return system
			},
			input: Input{CustomExecutable: "/games/engine", Workshop: "/games/workshop", WallpaperEngine: "/games/wallpaper_engine"},
			messages: []string{
				"linux-wallpaperengine not found (looked in: /games/engine)",
			},
		},
		{
			name: "custom engine found, path ignored",
			system: func() fakeSystem {
				system := healthySystem()
				system.binaries = map[string]bool{}
				return system
			},
			input: Input{CustomExecutable: "/games/engine", Workshop: "/games/workshop", WallpaperEngine: "/games/wallpaper_engine"},
		},
		{
			name: "engine missing from path",
			system: func() fakeSystem {
				system := healthySystem()
				system.binaries = map[string]bool{}
				return system
			},
			input: healthyInput,
			messages: []string{
				"linux-wallpaperengine not found (looked in: PATH)",
			},
		},
		{
			name:   "workshop dir missing on disk",
			system: func() fakeSystem { return healthySystem() },
			input:  Input{Workshop: "/games/gone", WallpaperEngine: "/games/wallpaper_engine"},
			messages: []string{
				"Workshop directory not found: /games/gone",
			},
		},
		{
			name:   "wallpaper engine dir not set",
			system: func() fakeSystem { return healthySystem() },
			input:  Input{Workshop: "/games/workshop"},
			messages: []string{
				"Wallpaper Engine directory not set and not detected",
			},
		},
		{
			name: "gif plugin missing",
			system: func() fakeSystem {
				system := healthySystem()
				delete(system.existing, "/qt/plugins/imageformats/libqgif.so")
				return system
			},
			input:    healthyInput,
			messages: []string{"Missing: Workshop previews (GIF) (imageformats/libqgif.so)"},
		},
		{
			name: "wayland plugin missing on a wayland session",
			system: func() fakeSystem {
				system := healthySystem()
				system.env = map[string]string{"XDG_SESSION_TYPE": "wayland"}
				return system
			},
			input:    healthyInput,
			messages: []string{"Missing: Wayland window support (platforms/libqwayland.so)"},
		},
		{
			name: "wayland plugin not needed on x11",
			system: func() fakeSystem {
				system := healthySystem()
				system.env = map[string]string{"XDG_SESSION_TYPE": "x11"}
				return system
			},
			input: healthyInput,
		},
		{
			name: "qml module missing",
			system: func() fakeSystem {
				system := healthySystem()
				delete(system.directories, "/qt/qml/QtQuick/Controls")
				return system
			},
			input:    healthyInput,
			messages: []string{"Missing: QML module QtQuick.Controls (QtQuick/Controls)"},
		},
	}

	for _, test := range tests {
		t.Run(test.name, func(t *testing.T) {
			checker := NewChecker(test.system().deps())
			var got []string
			for _, problem := range checker.Check(test.input) {
				got = append(got, problem.Message)
			}
			if !reflect.DeepEqual(got, test.messages) {
				t.Fatalf("messages = %q, want %q", got, test.messages)
			}
		})
	}
}

func TestProblemKinds(t *testing.T) {
	system := healthySystem()
	system.ldconfig = ""
	system.binaries = map[string]bool{}
	checker := NewChecker(system.deps())

	problems := checker.Check(Input{})

	kinds := make([]string, 0, len(problems))
	for _, problem := range problems {
		kinds = append(kinds, problem.Kind)
	}
	want := []string{KindQt, KindEngine, KindWorkshop, KindWallpaperEngine}
	if !reflect.DeepEqual(kinds, want) {
		t.Fatalf("kinds = %q, want %q", kinds, want)
	}
	for _, problem := range problems {
		if problem.Hint == "" {
			t.Errorf("problem %q has no hint", problem.Kind)
		}
	}
}

func TestVersionAtLeast(t *testing.T) {
	tests := []struct {
		version string
		want    bool
	}{
		{"6.12.1", true},
		{"6.5", true},
		{"6.4.2", false},
		{"5.15", false},
		{"7.0", true},
	}
	for _, test := range tests {
		if got := versionAtLeast(test.version, minQtVersion); got != test.want {
			t.Errorf("versionAtLeast(%q) = %v, want %v", test.version, got, test.want)
		}
	}
}

func TestQtProblemsSkippedWhenQtIsBundled(t *testing.T) {
	withoutQt := fakeSystem{}
	if problems := NewChecker(withoutQt.deps()).QtProblems(); len(problems) == 0 {
		t.Fatal("no Qt at all: QtProblems() is empty, want a problem")
	}

	bundled := fakeSystem{existing: map[string]bool{"/app/bin/qt.conf": true}}
	if problems := NewChecker(bundled.deps()).QtProblems(); len(problems) != 0 {
		t.Fatalf("bundled Qt: QtProblems() = %v, want none", problems)
	}
}
