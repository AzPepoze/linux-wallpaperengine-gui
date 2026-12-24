package testutil

import (
	"bytes"
	"fmt"
	"os"
	"path/filepath"
	"testing"
)

// ============================
// Config
// ============================

const realConfigRelPath = ".config/linux-wallpaperengine-gui/config.json"

// ============================
// Main logic
// ============================

// RunMain runs the suite with HOME pointed at a temp dir, so no test can
// reach the developer's real config. refreshPaths (config.InitPaths) must be
// called after the env change because package init runs before TestMain.
// It also fails the suite if the real config file changed during the run.
func RunMain(m *testing.M, refreshPaths func()) int {
	realConfigPath := ""
	var realConfigBefore []byte
	realConfigExisted := false
	if home := os.Getenv("HOME"); home != "" {
		realConfigPath = filepath.Join(home, realConfigRelPath)
		if data, err := os.ReadFile(realConfigPath); err == nil {
			realConfigBefore = data
			realConfigExisted = true
		}
	}

	tempHome, err := os.MkdirTemp("", "linux-wallpaperengine-gui-test-home-*")
	if err != nil {
		fmt.Fprintf(os.Stderr, "testutil: create temp home: %v\n", err)
		return 1
	}
	defer func() { _ = os.RemoveAll(tempHome) }()

	for key, value := range map[string]string{
		"HOME":            tempHome,
		"XDG_CONFIG_HOME": filepath.Join(tempHome, ".config"),
		"XDG_CACHE_HOME":  filepath.Join(tempHome, ".cache"),
	} {
		if err := os.Setenv(key, value); err != nil {
			fmt.Fprintf(os.Stderr, "testutil: set %s: %v\n", key, err)
			return 1
		}
	}
	refreshPaths()

	code := m.Run()

	if realConfigPath != "" {
		after, err := os.ReadFile(realConfigPath)
		existedAfter := err == nil
		if existedAfter != realConfigExisted || !bytes.Equal(after, realConfigBefore) {
			fmt.Fprintf(os.Stderr, "testutil: tests modified the real config file %s\n", realConfigPath)
			if code == 0 {
				code = 1
			}
		}
	}

	return code
}
