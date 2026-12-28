package engine

import (
	"os"
	"path/filepath"
	"reflect"
	"strings"
	"testing"
	"time"
)

const customHelpJSON = `{"schema":1,"version":"0.3.2","groups":[{"id":"custom","title":"Custom","options":[{"names":["--custom"],"kind":"flag","default":"","description":"Custom.","setting":true,"live":false}]}]}`

// azpepozeOptionsBody answers `--version` with an azpepoze line and `--help-json` with helpOutput, logging every call to logPath.
func azpepozeOptionsBody(logPath string, helpOutput string) string {
	return "echo \"$*\" >> '" + logPath + "'\n" +
		"case \"$1\" in\n" +
		"--help-json) printf '%s' '" + helpOutput + "' ;;\n" +
		"--version) echo 'linux-wallpaperengine 0.3.2 (azpepoze)' ;;\n" +
		"*) exit 1 ;;\nesac"
}

func countLinesWith(t *testing.T, logPath string, substring string) int {
	t.Helper()

	data, err := os.ReadFile(logPath)
	if err != nil && !os.IsNotExist(err) {
		t.Fatalf("failed to read call log: %v", err)
	}
	count := 0
	for _, line := range strings.Split(string(data), "\n") {
		if strings.Contains(line, substring) {
			count++
		}
	}
	return count
}

func TestOptionsUsesEngineListWhenValid(t *testing.T) {
	logPath := filepath.Join(t.TempDir(), "calls.log")
	script := writeFakeEngine(t, azpepozeOptionsBody(logPath, customHelpJSON))

	list := Options(script)
	if len(list.Groups) != 1 || list.Groups[0].ID != "custom" {
		t.Fatalf("Options() groups = %+v, want the engine's custom group", list.Groups)
	}
}

func TestOptionsFallsBackForOldEngine(t *testing.T) {
	script := writeFakeEngine(t, `echo 'linux-wallpaperengine 0.3.1 (azpepoze)'`)

	if got := Options(script); !reflect.DeepEqual(got, builtinOptions) {
		t.Fatalf("Options() for 0.3.1 = %+v, want the built-in list", got)
	}
}

func TestOptionsNeverRunsHelpJSONOnUpstream(t *testing.T) {
	logPath := filepath.Join(t.TempDir(), "calls.log")
	script := writeFakeEngine(t, "echo \"$*\" >> '"+logPath+"'\necho 'Wallpaper Engine for Linux'")

	if got := Options(script); !reflect.DeepEqual(got, builtinOptions) {
		t.Fatalf("Options() for upstream = %+v, want the built-in list", got)
	}
	if count := countLinesWith(t, logPath, "--help-json"); count != 0 {
		t.Fatalf("upstream engine received --help-json %d times, want 0", count)
	}
}

func TestOptionsReadsHelpJSONOncePerFile(t *testing.T) {
	logPath := filepath.Join(t.TempDir(), "calls.log")
	script := writeFakeEngine(t, azpepozeOptionsBody(logPath, customHelpJSON))

	Options(script)
	Options(script)

	if count := countLinesWith(t, logPath, "--help-json"); count != 1 {
		t.Fatalf("engine ran --help-json %d times, want 1", count)
	}
}

func TestOptionsHangReturnsBuiltinWithinLimit(t *testing.T) {
	previousTimeout := optionsTimeout
	optionsTimeout = 250 * time.Millisecond
	t.Cleanup(func() { optionsTimeout = previousTimeout })

	script := writeFakeEngine(t, "case \"$1\" in\n--help-json) exec sleep 10 ;;\n--version) echo 'linux-wallpaperengine 0.3.2 (azpepoze)' ;;\n*) exit 1 ;;\nesac")

	start := time.Now()
	if got := Options(script); !reflect.DeepEqual(got, builtinOptions) {
		t.Fatalf("Options() for hanging engine = %+v, want the built-in list", got)
	}
	if elapsed := time.Since(start); elapsed > 3*time.Second {
		t.Fatalf("options read took too long to time out: %v", elapsed)
	}
}

func TestOptionsTimeoutIsNotCached(t *testing.T) {
	previousTimeout := optionsTimeout
	optionsTimeout = 250 * time.Millisecond
	t.Cleanup(func() { optionsTimeout = previousTimeout })

	marker := filepath.Join(t.TempDir(), "ready")
	script := writeFakeEngine(t, "case \"$1\" in\n--help-json)\nif [ -f '"+marker+"' ]; then printf '%s' '"+customHelpJSON+"'; exit 0; fi\nexec sleep 10 ;;\n--version) echo 'linux-wallpaperengine 0.3.2 (azpepoze)' ;;\n*) exit 1 ;;\nesac")

	if got := Options(script); !reflect.DeepEqual(got, builtinOptions) {
		t.Fatalf("Options() before the engine was ready = %+v, want the built-in list", got)
	}

	if err := os.WriteFile(marker, nil, 0644); err != nil {
		t.Fatalf("failed to create marker: %v", err)
	}
	if list := Options(script); len(list.Groups) != 1 || list.Groups[0].ID != "custom" {
		t.Fatalf("Options() after the timeout was not cached = %+v, want the engine's custom group", list.Groups)
	}
}

func TestBuiltinOptionsFileIsValid(t *testing.T) {
	list, ok := parseOptionList(builtinOptionsJSON)
	if !ok {
		t.Fatalf("builtin-options.json is not a schema 1 option list with groups")
	}
	if len(list.Groups) == 0 {
		t.Fatalf("builtin-options.json has no groups")
	}
}

func TestBuiltinOptionsEnumsHaveChoices(t *testing.T) {
	for _, group := range builtinOptions.Groups {
		for _, option := range group.Options {
			if option.Kind == "enum" && len(option.Choices) == 0 {
				t.Fatalf("enum option %v has no choices", option.Names)
			}
		}
	}
}

func TestBuiltinOptionNamesAreUnique(t *testing.T) {
	seen := make(map[string]bool)
	for _, group := range builtinOptions.Groups {
		for _, option := range group.Options {
			for _, name := range option.Names {
				if seen[name] {
					t.Fatalf("option name %q appears more than once", name)
				}
				seen[name] = true
			}
		}
	}
}

func TestBuiltinSettingsListsEverySettingOnce(t *testing.T) {
	listed := map[string]int{}
	for _, group := range builtinOptions.Settings {
		for _, name := range group.Options {
			listed[name]++
		}
	}
	for _, group := range builtinOptions.Groups {
		for _, option := range group.Options {
			if option.Setting && listed[option.LongName()] != 1 {
				t.Fatalf("setting %s is in %d settings groups, want 1", option.LongName(), listed[option.LongName()])
			}
		}
	}
}
