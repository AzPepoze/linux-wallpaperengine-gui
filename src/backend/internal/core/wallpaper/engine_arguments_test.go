package wallpaper

import (
	"os"
	"path/filepath"
	"reflect"
	"testing"

	"linux-wallpaperengine-gui/src/backend/internal/config"
	"linux-wallpaperengine-gui/src/backend/internal/platform/engine"
	"linux-wallpaperengine-gui/src/backend/internal/platform/process"
)

// ============================
// Helpers
// ============================

// testOptions is a small option list in the shape --help-json describes.
func testOptions() engine.OptionList {
	return engine.OptionList{Groups: []engine.OptionGroup{{
		ID: "main",
		Options: []engine.Option{
			{Names: []string{"-f", "--fps"}, Kind: "int", Setting: true, Live: true},
			{Names: []string{"-s", "--silent"}, Kind: "flag", Setting: true},
			{Names: []string{"--volume"}, Kind: "int", Setting: true, Live: true},
			{Names: []string{"--noautomute"}, Kind: "flag", Setting: true},
			{Names: []string{"--some-real"}, Kind: "real", Setting: true},
			{Names: []string{"--clamp"}, Kind: "string", Setting: true},
			{Names: []string{"--scaling"}, Kind: "enum", Choices: []string{"default", "stretch", "fit"}, Setting: true},
			{Names: []string{"--layer"}, Kind: "enum", Choices: []string{"background", "bottom", "top"}, Setting: true, Live: false},
			{Names: []string{"--audio-device"}, Kind: "string", Setting: true},
			{Names: []string{"--fullscreen-pause-ignore-appid"}, Kind: "repeat", Setting: true},
			{Names: []string{"--not-setting"}, Kind: "flag", Setting: false},
			{Names: []string{"--no-fullscreen-pause"}, Kind: "flag", Setting: false},
		},
	}}}
}

func argumentsFor(t *testing.T, options engine.OptionList, values map[string]any) []string {
	t.Helper()
	return engineArguments(options, values)
}

// ============================
// Tests
// ============================

func TestEngineArgumentsTable(t *testing.T) {
	tests := []struct {
		name   string
		values map[string]any
		want   []string
	}{
		{name: "flag on", values: map[string]any{"--noautomute": true}, want: []string{"--noautomute"}},
		{name: "flag off", values: map[string]any{"--noautomute": false}, want: nil},
		{name: "flag not a bool", values: map[string]any{"--noautomute": "yes"}, want: nil},
		{name: "whole number has no decimal point", values: map[string]any{"--fps": 60.0}, want: []string{"-f", "60"}},
		{name: "real keeps its decimals", values: map[string]any{"--some-real": 1.5}, want: []string{"--some-real", "1.5"}},
		{name: "int with text is skipped", values: map[string]any{"--fps": "30"}, want: nil},
		{name: "string sent", values: map[string]any{"--clamp": "border"}, want: []string{"--clamp", "border"}},
		{name: "empty string skipped", values: map[string]any{"--clamp": ""}, want: nil},
		{name: "enum choice sent", values: map[string]any{"--scaling": "fit"}, want: []string{"--scaling", "fit"}},
		{name: "enum value not in choices skipped", values: map[string]any{"--scaling": "zoom"}, want: nil},
		{name: "repeat once per entry", values: map[string]any{"--fullscreen-pause-ignore-appid": []any{"a", "b"}}, want: []string{"--fullscreen-pause-ignore-appid", "a", "--fullscreen-pause-ignore-appid", "b"}},
		{name: "null skipped", values: map[string]any{"--fps": nil}, want: nil},
		{name: "missing skipped", values: map[string]any{}, want: nil},
		{name: "not a setting skipped", values: map[string]any{"--not-setting": true}, want: nil},
		{name: "value under a short name", values: map[string]any{"-f": 45.0}, want: []string{"-f", "45"}},
	}

	for _, test := range tests {
		t.Run(test.name, func(t *testing.T) {
			got := argumentsFor(t, testOptions(), test.values)
			if !reflect.DeepEqual(got, test.want) {
				t.Fatalf("engineArguments = %q, want %q", got, test.want)
			}
		})
	}
}

func TestEngineArgumentsFollowListOrder(t *testing.T) {
	values := map[string]any{"--layer": "top", "--fps": 30.0, "--noautomute": true}
	got := argumentsFor(t, testOptions(), values)
	want := []string{"-f", "30", "--noautomute", "--layer", "top"}
	if !reflect.DeepEqual(got, want) {
		t.Fatalf("engineArguments = %q, want %q", got, want)
	}
}

func TestEngineArgumentsDropVolumeWhenSilent(t *testing.T) {
	volume := map[string]any{"--volume": 40.0}

	withSilent := map[string]any{"--volume": 40.0, "--silent": true}
	if got := argumentsFor(t, testOptions(), withSilent); containsArgument(got, "--volume") {
		t.Fatalf("silent on: engineArguments = %q, want no --volume", got)
	}

	withoutSilent := argumentsFor(t, testOptions(), volume)
	if !reflect.DeepEqual(withoutSilent, []string{"--volume", "40"}) {
		t.Fatalf("silent off: engineArguments = %q, want --volume 40", withoutSilent)
	}
}

func TestEngineArgumentsSilentSendsShortName(t *testing.T) {
	got := argumentsFor(t, testOptions(), map[string]any{"--silent": true})
	if !reflect.DeepEqual(got, []string{"-s"}) {
		t.Fatalf("engineArguments = %q, want [-s]", got)
	}
}

func TestRestartKeyIgnoresLiveOptions(t *testing.T) {
	options := testOptions()
	base := restartKey(config.AppConfig{EngineOptions: map[string]any{"--volume": 50.0}}, options, []string{"-r", "DP-1"})
	changed := restartKey(config.AppConfig{EngineOptions: map[string]any{"--volume": 80.0}}, options, []string{"-r", "DP-1"})
	if base != changed {
		t.Fatalf("volume change changed the restart key:\n%s\n%s", base, changed)
	}
}

func TestRestartKeyChangesForNonLiveLayer(t *testing.T) {
	options := testOptions()
	top := restartKey(config.AppConfig{EngineOptions: map[string]any{"--layer": "top"}}, options, []string{"-r", "DP-1"})
	bottom := restartKey(config.AppConfig{EngineOptions: map[string]any{"--layer": "bottom"}}, options, []string{"-r", "DP-1"})
	if top == bottom {
		t.Fatalf("layer change left the restart key unchanged: %s", top)
	}
}

func TestRestartKeyChangesWhenScalingRemoved(t *testing.T) {
	options := testOptions()
	with := restartKey(config.AppConfig{EngineOptions: map[string]any{"--scaling": "fit"}}, options, []string{"-r", "DP-1"})
	without := restartKey(config.AppConfig{EngineOptions: map[string]any{}}, options, []string{"-r", "DP-1"})
	if with == without {
		t.Fatalf("removing --scaling left the restart key unchanged: %s", with)
	}
}

func TestRestartKeyTreatsFPSZeroAsUnset(t *testing.T) {
	options := testOptions()
	zero := restartKey(config.AppConfig{EngineOptions: map[string]any{"--fps": 0.0}}, options, []string{"-r", "DP-1"})
	unset := restartKey(config.AppConfig{EngineOptions: map[string]any{}}, options, []string{"-r", "DP-1"})
	if zero != unset {
		t.Fatalf("fps 0 and unset differ:\n%s\n%s", zero, unset)
	}
}

func TestNoFullscreenPauseOnlyWhenOptionListed(t *testing.T) {
	conf := config.NewDefaultConfig()
	conf.NoFullscreenPause = true
	service := NewService(process.NewManager())

	_, listed, _ := service.buildWallpaperCommandInternal(conf, testOptions(), []string{"-r", "DP-1"}, "some-wallpaper")
	if count := countArgument(listed, "--no-fullscreen-pause"); count != 1 {
		t.Fatalf("listed option: --no-fullscreen-pause sent %d times, want once (args %q)", count, listed)
	}

	_, unlisted, _ := service.buildWallpaperCommandInternal(conf, engine.OptionList{}, []string{"-r", "DP-1"}, "some-wallpaper")
	if containsArgument(unlisted, "--no-fullscreen-pause") {
		t.Fatalf("unlisted option: args %q have --no-fullscreen-pause", unlisted)
	}
}

func TestDesiredWallpaperSendsSortedPropertyNames(t *testing.T) {
	useTypedEngineDir(t, filepath.Join(t.TempDir(), "missing"))
	if err := config.EnsureInitialized(); err != nil {
		t.Fatal(err)
	}
	conf := config.NewDefaultConfig()
	conf.WallpaperProperties = map[string]map[string]string{"w1": {"zeta": "1", "alpha": "2"}}
	service := NewService(process.NewManager())

	desired := service.buildWallpaperCommand(conf, testOptions(), "DP-1", "w1")
	if want := []string{"alpha", "zeta"}; !reflect.DeepEqual(desired.PropertyNames, want) {
		t.Fatalf("PropertyNames = %q, want %q", desired.PropertyNames, want)
	}
	if desired.Wallpaper != "w1" || desired.Screen != "DP-1" {
		t.Fatalf("Wallpaper = %q, Screen = %q", desired.Wallpaper, desired.Screen)
	}
}

func TestSameWallpaperKeyIsFPSForWebOnly(t *testing.T) {
	workshop := t.TempDir()
	useTypedEngineDir(t, filepath.Join(t.TempDir(), "missing"))
	config.WorkshopPath = workshop
	writeProject(t, filepath.Join(workshop, "web-one"), `{"title":"Web","file":"index.html","preview":"p.png","type":"Web"}`)
	writeProject(t, filepath.Join(workshop, "scene-one"), `{"title":"Scene","file":"scene.pkg","preview":"p.png","type":"Scene"}`)

	conf := config.NewDefaultConfig()
	conf.EngineOptions = map[string]any{"--fps": 30.0}

	if got := sameWallpaperKey(conf, "web-one"); got != "30" {
		t.Fatalf("web key = %q, want 30", got)
	}
	if got := sameWallpaperKey(conf, "scene-one"); got != "" {
		t.Fatalf("scene key = %q, want empty", got)
	}
}

func writeProject(t *testing.T, dir, projectJSON string) {
	t.Helper()
	if err := os.MkdirAll(dir, 0o755); err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(filepath.Join(dir, "project.json"), []byte(projectJSON), 0o644); err != nil {
		t.Fatal(err)
	}
}

func countArgument(args []string, want string) int {
	count := 0
	for _, arg := range args {
		if arg == want {
			count++
		}
	}
	return count
}

func containsArgument(args []string, want string) bool {
	for _, arg := range args {
		if arg == want {
			return true
		}
	}
	return false
}
