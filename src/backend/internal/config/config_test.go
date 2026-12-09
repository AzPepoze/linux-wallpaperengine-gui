package config

import (
	"os"
	"path/filepath"
	"strings"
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
