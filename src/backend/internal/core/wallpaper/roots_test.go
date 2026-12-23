package wallpaper

import (
	"encoding/json"
	"os"
	"path/filepath"
	"testing"

	"linux-wallpaperengine-gui/src/backend/internal/config"
)

func setExtraWallpaperDirs(t *testing.T, dirs ...string) {
	t.Helper()
	conf, err := config.ReadConfig()
	if err != nil {
		t.Fatal(err)
	}
	conf.ExtraWallpaperDirs = dirs
	data, err := json.Marshal(conf)
	if err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(config.ConfigPath, data, 0o644); err != nil {
		t.Fatal(err)
	}
}

func TestWallpapersComeFromEveryRootAndEarlierRootsWin(t *testing.T) {
	workshop, extra := t.TempDir(), t.TempDir()
	setupWallpaperEnv(t, workshop)
	setExtraWallpaperDirs(t, filepath.Join(workshop, "missing"), extra)
	if err := config.EnsureInitialized(); err != nil {
		t.Fatal(err)
	}
	builtIn, mine := projectsDir("defaultprojects"), projectsDir("myprojects")

	want := map[string]string{
		"in-workshop": writeTestWallpaper(t, workshop, "in-workshop", "x", ""),
		"in-builtin":  writeTestWallpaper(t, builtIn, "in-builtin", "x", ""),
		"in-mine":     writeTestWallpaper(t, mine, "in-mine", "x", ""),
		"in-extra":    writeTestWallpaper(t, extra, "in-extra", "x", ""),
		"everywhere":  writeTestWallpaper(t, workshop, "everywhere", "x", ""),
		"mine-extra":  writeTestWallpaper(t, mine, "mine-extra", "x", ""),
	}
	for _, root := range []string{builtIn, mine, extra} {
		writeTestWallpaper(t, root, "everywhere", "x", "")
	}
	writeTestWallpaper(t, extra, "mine-extra", "x", "")

	found, err := GetWallpapers()
	if err != nil {
		t.Fatal(err)
	}
	if len(found) != len(want) {
		t.Errorf("found %d wallpapers, want %d", len(found), len(want))
	}
	for name, dir := range want {
		if found[name].FolderPath != dir {
			t.Errorf("listed %s from %q, want %q", name, found[name].FolderPath, dir)
		}
		if got := ResolveWallpaperDir(name); got != dir {
			t.Errorf("ResolveWallpaperDir(%s) = %q, want %q", name, got, dir)
		}
	}
}
