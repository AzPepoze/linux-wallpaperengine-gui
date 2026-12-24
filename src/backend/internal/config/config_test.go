package config

import (
	"fmt"
	"os"
	"path/filepath"
	"strings"
	"sync"
	"testing"

	"linux-wallpaperengine-gui/src/backend/internal/testutil"
)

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
	if conf.FPS != 30 {
		t.Fatalf("ReadConfig FPS=%d, want 30 (known fields still load)", conf.FPS)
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
	for _, path := range []string{workshopDir, engineDir} {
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
