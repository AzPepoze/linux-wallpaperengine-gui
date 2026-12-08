package config

import (
	"os"
	"path/filepath"
	"strings"
	"testing"
)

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
