package config

import (
	"encoding/json"
	"fmt"
	"os"
	"path/filepath"
	"strings"
	"sync"
	"testing"

	"linux-wallpaperengine-gui/src/backend/internal/testutil"
)

// ============================
// Helpers
// ============================

// pathFixture holds folders the path tests point the config at.
type pathFixture struct {
	base            string
	missing         string
	noSteam         string
	steamRoot       string
	engineDir       string
	workshopDir     string
	engineNoAssets  string
	homeEngineDir   string
	homeWorkshopDir string
}

func newPathFixture(t *testing.T) pathFixture {
	t.Helper()
	base := t.TempDir()
	steamRoot := filepath.Join(base, "steam")
	f := pathFixture{
		base:           base,
		missing:        filepath.Join(base, "missing"),
		noSteam:        filepath.Join(base, "no-steam"),
		steamRoot:      steamRoot,
		engineDir:      filepath.Join(steamRoot, "steamapps", "common", "wallpaper_engine"),
		workshopDir:    filepath.Join(steamRoot, "steamapps", "workshop", "content", "431960"),
		engineNoAssets: filepath.Join(base, "engine-no-assets"),
	}
	f.homeEngineDir = makeHomeDir(t, "wallpaper_engine")
	f.homeWorkshopDir = makeHomeDir(t, "workshop")
	for _, dir := range []string{filepath.Join(f.engineDir, "assets"), f.workshopDir, f.engineNoAssets, filepath.Join(f.homeEngineDir, "assets")} {
		mkdirAll(t, dir)
	}
	return f
}

// makeHomeDir creates a folder under HomePath (the test HOME) so "~/" paths can reach it.
func makeHomeDir(t *testing.T, relPath string) string {
	t.Helper()
	root, err := os.MkdirTemp(HomePath, "config-test-")
	if err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() { _ = os.RemoveAll(root) })
	mkdirAll(t, filepath.Join(root, relPath))
	return filepath.Join(root, relPath)
}

func mkdirAll(t *testing.T, dir string) {
	t.Helper()
	if err := os.MkdirAll(dir, 0755); err != nil {
		t.Fatal(err)
	}
}

// homeRelative returns the "~/" spelling of a folder under HomePath.
func homeRelative(t *testing.T, dir string) string {
	t.Helper()
	rel, err := filepath.Rel(HomePath, dir)
	if err != nil {
		t.Fatal(err)
	}
	return "~/" + filepath.ToSlash(rel)
}

// resolvePathsFor writes conf as the config file, runs EnsureInitialized and returns the resolved pair.
func resolvePathsFor(t *testing.T, conf AppConfig) (workshopPath string, wallpaperEnginePath string) {
	t.Helper()
	originalConfigPath := ConfigPath
	originalWorkshopPath := WorkshopPath
	originalWallpaperEnginePath := WallpaperEnginePath
	t.Cleanup(func() {
		ConfigPath = originalConfigPath
		WorkshopPath = originalWorkshopPath
		WallpaperEnginePath = originalWallpaperEnginePath
	})

	ConfigPath = filepath.Join(t.TempDir(), "config.json")
	data, err := json.Marshal(conf)
	if err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(ConfigPath, data, 0644); err != nil {
		t.Fatal(err)
	}
	if err := EnsureInitialized(); err != nil {
		t.Fatal(err)
	}
	return ResolvedPaths()
}

func assertResolved(t *testing.T, name, got, want string) {
	t.Helper()
	if got != want {
		t.Fatalf("%s = %q, want %q", name, got, want)
	}
}

// ============================
// Tests
// ============================

func TestWallpaperEngineDirResolution(t *testing.T) {
	tests := []struct {
		name  string
		conf  func(f pathFixture, conf *AppConfig)
		steam func(f pathFixture) []string
		want  func(f pathFixture) string
	}{
		{
			name: "typed folder missing",
			conf: func(f pathFixture, conf *AppConfig) { conf.WallpaperEngineDir = f.missing },
			want: func(f pathFixture) string { return "" },
		},
		{
			name: "typed folder without assets",
			conf: func(f pathFixture, conf *AppConfig) { conf.WallpaperEngineDir = f.engineNoAssets },
			want: func(f pathFixture) string { return "" },
		},
		{
			name: "typed folder valid",
			conf: func(f pathFixture, conf *AppConfig) { conf.WallpaperEngineDir = f.engineDir },
			want: func(f pathFixture) string { return f.engineDir },
		},
		{
			name: "typed home folder valid",
			conf: func(f pathFixture, conf *AppConfig) { conf.WallpaperEngineDir = homeRelative(t, f.homeEngineDir) },
			want: func(f pathFixture) string { return f.homeEngineDir },
		},
		{
			name:  "typed folder bad while a valid one is in steam paths",
			conf:  func(f pathFixture, conf *AppConfig) { conf.WallpaperEngineDir = f.missing },
			steam: func(f pathFixture) []string { return []string{f.steamRoot} },
			want:  func(f pathFixture) string { return "" },
		},
		{
			name:  "empty field auto-detects",
			conf:  func(f pathFixture, conf *AppConfig) {},
			steam: func(f pathFixture) []string { return []string{f.steamRoot} },
			want:  func(f pathFixture) string { return f.engineDir },
		},
		{
			name: "empty field skips a steam candidate without assets",
			conf: func(f pathFixture, conf *AppConfig) {},
			steam: func(f pathFixture) []string {
				noAssetsRoot := filepath.Join(f.base, "steam-no-assets")
				mkdirAll(t, filepath.Join(noAssetsRoot, "steamapps", "common", "wallpaper_engine"))
				return []string{noAssetsRoot, f.steamRoot}
			},
			want: func(f pathFixture) string { return f.engineDir },
		},
	}

	for _, test := range tests {
		t.Run(test.name, func(t *testing.T) {
			f := newPathFixture(t)
			conf := NewDefaultConfig()
			conf.SteamPaths = []string{f.noSteam}
			if test.steam != nil {
				conf.SteamPaths = test.steam(f)
			}
			test.conf(f, &conf)

			_, got := resolvePathsFor(t, conf)
			assertResolved(t, "wallpaper engine path", got, test.want(f))
		})
	}
}

func TestWorkshopDirResolution(t *testing.T) {
	tests := []struct {
		name  string
		conf  func(f pathFixture, conf *AppConfig)
		steam func(f pathFixture) []string
		want  func(f pathFixture) string
	}{
		{
			name:  "typed folder missing, no derivation or detection",
			conf:  func(f pathFixture, conf *AppConfig) { conf.WorkshopDir = f.missing },
			steam: func(f pathFixture) []string { return []string{f.steamRoot} },
			want:  func(f pathFixture) string { return "" },
		},
		{
			name: "typed folder valid",
			conf: func(f pathFixture, conf *AppConfig) { conf.WorkshopDir = f.workshopDir },
			want: func(f pathFixture) string { return f.workshopDir },
		},
		{
			name: "typed home folder valid",
			conf: func(f pathFixture, conf *AppConfig) { conf.WorkshopDir = homeRelative(t, f.homeWorkshopDir) },
			want: func(f pathFixture) string { return f.homeWorkshopDir },
		},
		{
			name:  "empty field derives from the wallpaper engine path",
			conf:  func(f pathFixture, conf *AppConfig) {},
			steam: func(f pathFixture) []string { return []string{f.steamRoot} },
			want:  func(f pathFixture) string { return f.workshopDir },
		},
		{
			name:  "empty field auto-detects when no wallpaper engine is found",
			conf:  func(f pathFixture, conf *AppConfig) { conf.WallpaperEngineDir = f.missing },
			steam: func(f pathFixture) []string { return []string{f.steamRoot} },
			want:  func(f pathFixture) string { return f.workshopDir },
		},
	}

	for _, test := range tests {
		t.Run(test.name, func(t *testing.T) {
			f := newPathFixture(t)
			conf := NewDefaultConfig()
			conf.SteamPaths = []string{f.noSteam}
			if test.steam != nil {
				conf.SteamPaths = test.steam(f)
			}
			test.conf(f, &conf)

			got, _ := resolvePathsFor(t, conf)
			assertResolved(t, "workshop path", got, test.want(f))
		})
	}
}

func TestMain(m *testing.M) {
	os.Exit(testutil.RunMain(m, InitPaths))
}

func TestReadConfigIgnoresRemovedUIBackendKey(t *testing.T) {
	originalConfigPath := ConfigPath
	t.Cleanup(func() { ConfigPath = originalConfigPath })

	ConfigPath = filepath.Join(t.TempDir(), "config.json")
	oldConfigJSON := `{"FPS": 30, "uiBackend": "electron"}`
	if err := os.WriteFile(ConfigPath, []byte(oldConfigJSON), 0644); err != nil {
		t.Fatal(err)
	}

	conf, err := ReadConfig()
	if err != nil {
		t.Fatalf("ReadConfig with removed uiBackend key: %v", err)
	}
	if got := conf.EngineOptions["--fps"]; got != 30.0 {
		t.Fatalf("ReadConfig --fps = %v, want 30 (moved from FPS)", got)
	}

	if err := WriteConfig(conf); err != nil {
		t.Fatalf("WriteConfig: %v", err)
	}
	written, err := os.ReadFile(ConfigPath)
	if err != nil {
		t.Fatal(err)
	}
	if strings.Contains(string(written), "uiBackend") {
		t.Fatalf("rewritten config still contains uiBackend:\n%s", written)
	}
}

func TestResolvedPathsNeverShowsHalfInitializedPair(t *testing.T) {
	originalConfigPath := ConfigPath
	originalWorkshopPath := WorkshopPath
	originalWallpaperEnginePath := WallpaperEnginePath
	t.Cleanup(func() {
		ConfigPath = originalConfigPath
		WorkshopPath = originalWorkshopPath
		WallpaperEnginePath = originalWallpaperEnginePath
	})

	dir := t.TempDir()
	workshopDir := filepath.Join(dir, "workshop")
	engineDir := filepath.Join(dir, "wallpaper_engine")
	for _, path := range []string{workshopDir, filepath.Join(engineDir, "assets")} {
		if err := os.MkdirAll(path, 0755); err != nil {
			t.Fatal(err)
		}
	}
	ConfigPath = filepath.Join(dir, "config.json")
	confJSON := fmt.Sprintf(`{"workshopDir": %q, "wallpaperEngineDir": %q}`, workshopDir, engineDir)
	if err := os.WriteFile(ConfigPath, []byte(confJSON), 0644); err != nil {
		t.Fatal(err)
	}
	if err := EnsureInitialized(); err != nil {
		t.Fatal(err)
	}

	const workers = 8
	const iterations = 50
	var wg sync.WaitGroup
	failures := make(chan string, workers*iterations)
	for worker := 0; worker < workers; worker++ {
		wg.Add(1)
		go func() {
			defer wg.Done()
			for i := 0; i < iterations; i++ {
				if err := EnsureInitialized(); err != nil {
					failures <- err.Error()
					return
				}
				workshopPath, wallpaperEnginePath := ResolvedPaths()
				if workshopPath != workshopDir || wallpaperEnginePath != engineDir {
					failures <- fmt.Sprintf("paths = (%q, %q), want (%q, %q)", workshopPath, wallpaperEnginePath, workshopDir, engineDir)
					return
				}
			}
		}()
	}
	wg.Wait()
	close(failures)
	for failure := range failures {
		t.Fatal(failure)
	}
}

func TestScrollSpeedDefaultAndRoundTrip(t *testing.T) {
	originalConfigPath := ConfigPath
	t.Cleanup(func() { ConfigPath = originalConfigPath })

	ConfigPath = filepath.Join(t.TempDir(), "config.json")
	if got := NewDefaultConfig().ScrollSpeed; got != 1 {
		t.Fatalf("default ScrollSpeed = %v, want 1", got)
	}

	if err := os.WriteFile(ConfigPath, []byte(`{"FPS": 30}`), 0644); err != nil {
		t.Fatal(err)
	}
	conf, err := ReadConfig()
	if err != nil {
		t.Fatalf("ReadConfig without scrollSpeed: %v", err)
	}
	if conf.ScrollSpeed != 1 {
		t.Fatalf("ScrollSpeed without key = %v, want default 1", conf.ScrollSpeed)
	}

	conf.ScrollSpeed = 4.5
	if err := WriteConfig(conf); err != nil {
		t.Fatalf("WriteConfig: %v", err)
	}
	reloaded, err := ReadConfig()
	if err != nil {
		t.Fatalf("ReadConfig after write: %v", err)
	}
	if reloaded.ScrollSpeed != 4.5 {
		t.Fatalf("ScrollSpeed round trip = %v, want 4.5", reloaded.ScrollSpeed)
	}
}

func TestZeroValuesSurviveSaving(t *testing.T) {
	originalConfigPath := ConfigPath
	t.Cleanup(func() { ConfigPath = originalConfigPath })
	ConfigPath = filepath.Join(t.TempDir(), "config.json")

	conf := NewDefaultConfig()
	if !conf.EnableGridWarpAnimation {
		t.Fatal("default EnableGridWarpAnimation = false, want true")
	}
	conf.EnableGridWarpAnimation = false
	conf.UiTransparency = 0
	conf.ScreenshotDelay = 0
	if err := WriteConfig(conf); err != nil {
		t.Fatalf("WriteConfig: %v", err)
	}
	reloaded, err := ReadConfig()
	if err != nil {
		t.Fatalf("ReadConfig: %v", err)
	}
	if reloaded.EnableGridWarpAnimation || reloaded.UiTransparency != 0 || reloaded.ScreenshotDelay != 0 {
		t.Fatalf("after saving: warp=%v transparency=%d delay=%d, want false, 0, 0",
			reloaded.EnableGridWarpAnimation, reloaded.UiTransparency, reloaded.ScreenshotDelay)
	}
}
