package wallpaper

import (
	"encoding/json"
	"os"
	"path/filepath"
	"slices"
	"testing"

	"linux-wallpaperengine-gui/src/backend/internal/config"
	"linux-wallpaperengine-gui/src/backend/internal/platform/engine"
	"linux-wallpaperengine-gui/src/backend/internal/platform/process"
)

// ============================
// Helpers
// ============================

// useTypedEngineDir points the config at typedDir as the Wallpaper Engine folder for the rest of the test.
func useTypedEngineDir(t *testing.T, typedDir string) {
	t.Helper()
	originalConfigPath := config.ConfigPath
	originalWorkshopPath := config.WorkshopPath
	originalWallpaperEnginePath := config.WallpaperEnginePath
	t.Cleanup(func() {
		config.ConfigPath = originalConfigPath
		config.WorkshopPath = originalWorkshopPath
		config.WallpaperEnginePath = originalWallpaperEnginePath
	})

	config.ConfigPath = filepath.Join(t.TempDir(), "config.json")
	conf := config.NewDefaultConfig()
	conf.WallpaperEngineDir = typedDir
	conf.WorkshopDir = t.TempDir()
	conf.SteamPaths = []string{t.TempDir()}
	conf.CustomExecutableLocation = filepath.Join(t.TempDir(), "missing-engine")
	data, err := json.Marshal(conf)
	if err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(config.ConfigPath, data, 0o644); err != nil {
		t.Fatal(err)
	}
}

// assetsArgument returns the value after --assets-dir and whether the flag is present.
func assetsArgument(args []string) (string, bool) {
	index := slices.Index(args, "--assets-dir")
	if index < 0 || index+1 >= len(args) {
		return "", index >= 0
	}
	return args[index+1], true
}

func buildCommandArgs(t *testing.T) []string {
	t.Helper()
	conf, err := config.ReadConfig()
	if err != nil {
		t.Fatal(err)
	}
	service := NewService(process.NewManager())
	_, args, _ := service.buildWallpaperCommandInternal(conf, engine.OptionList{}, []string{"-r", "DP-1"}, "some-wallpaper")
	return args
}

// ============================
// Tests
// ============================

func TestBuiltCommandOmitsAssetsDirForMissingTypedEngine(t *testing.T) {
	useTypedEngineDir(t, filepath.Join(t.TempDir(), "missing"))
	if err := config.EnsureInitialized(); err != nil {
		t.Fatal(err)
	}

	if value, present := assetsArgument(buildCommandArgs(t)); present {
		t.Fatalf("--assets-dir present with value %q, want absent for a missing typed folder", value)
	}
}

func TestBuiltCommandUsesResolvedHomeEngineDir(t *testing.T) {
	engineDir, err := os.MkdirTemp(config.HomePath, "service-test-")
	if err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() { _ = os.RemoveAll(engineDir) })
	if err := os.MkdirAll(filepath.Join(engineDir, "assets"), 0o755); err != nil {
		t.Fatal(err)
	}
	relative, err := filepath.Rel(config.HomePath, engineDir)
	if err != nil {
		t.Fatal(err)
	}

	useTypedEngineDir(t, "~/"+filepath.ToSlash(relative))
	if err := config.EnsureInitialized(); err != nil {
		t.Fatal(err)
	}

	value, present := assetsArgument(buildCommandArgs(t))
	if !present {
		t.Fatal("--assets-dir absent, want the resolved home folder")
	}
	if want := filepath.Join(engineDir, "assets"); value != want {
		t.Fatalf("--assets-dir = %q, want %q", value, want)
	}
}
