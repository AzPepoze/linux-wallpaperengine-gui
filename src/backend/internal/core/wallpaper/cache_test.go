package wallpaper

import (
	"encoding/json"
	"fmt"
	"os"
	"path/filepath"
	"reflect"
	"syscall"
	"testing"
	"time"

	"linux-wallpaperengine-gui/src/backend/internal/config"
	"linux-wallpaperengine-gui/src/backend/internal/core/thumbnail"
)

// ============================
// Helpers
// ============================

func setupWallpaperEnv(t *testing.T, wallpaperDir string) {
	t.Helper()
	base := t.TempDir()
	oldConfigPath := config.ConfigPath
	oldWorkshopPath := config.WorkshopPath
	oldWallpaperEnginePath := config.WallpaperEnginePath

	engineDir := filepath.Join(base, "engine")
	if err := os.MkdirAll(engineDir, 0o755); err != nil {
		t.Fatal(err)
	}

	config.ConfigPath = filepath.Join(base, "config", "config.json")
	if err := os.MkdirAll(filepath.Dir(config.ConfigPath), 0o755); err != nil {
		t.Fatal(err)
	}

	conf := config.NewDefaultConfig()
	conf.WorkshopDir = wallpaperDir
	conf.WallpaperEngineDir = engineDir
	data, err := json.Marshal(conf)
	if err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(config.ConfigPath, data, 0o644); err != nil {
		t.Fatal(err)
	}

	t.Cleanup(func() {
		config.ConfigPath = oldConfigPath
		config.WorkshopPath = oldWorkshopPath
		config.WallpaperEnginePath = oldWallpaperEnginePath
	})
}

func writeTestWallpaper(t *testing.T, baseDir, folderName, title, preview string) string {
	t.Helper()
	folderPath := filepath.Join(baseDir, folderName)
	if err := os.MkdirAll(folderPath, 0o755); err != nil {
		t.Fatal(err)
	}
	project := fmt.Sprintf(`{"title":%q,"preview":%q,"file":"scene.pkg"}`, title, preview)
	if err := os.WriteFile(filepath.Join(folderPath, "project.json"), []byte(project), 0o644); err != nil {
		t.Fatal(err)
	}
	return folderPath
}

func readCacheFile(t *testing.T) metadataCache {
	t.Helper()
	data, err := os.ReadFile(wallpaperCachePath())
	if err != nil {
		t.Fatalf("read cache: %v", err)
	}
	var cache metadataCache
	if err := json.Unmarshal(data, &cache); err != nil {
		t.Fatalf("decode cache: %v", err)
	}
	return cache
}

func serialScan(basePath string) (map[string]WallpaperData, error) {
	wallpapers := make(map[string]WallpaperData)
	entries, err := os.ReadDir(basePath)
	if err != nil {
		return wallpapers, err
	}
	for _, entry := range entries {
		if !entry.IsDir() {
			continue
		}
		folderName := entry.Name()
		folderPath := filepath.Join(basePath, folderName)
		data, err := os.ReadFile(filepath.Join(folderPath, "project.json"))
		if err != nil {
			continue
		}
		var projectData WallpaperProjectData
		if err := json.Unmarshal(data, &projectData); err != nil {
			continue
		}
		var previewPath string
		if projectData.Preview != "" {
			previewPath = fmt.Sprintf("wallpaper://%s", filepath.Join(folderPath, projectData.Preview))
		}
		var installDate int64
		if info, err := entry.Info(); err == nil {
			if stat, ok := info.Sys().(*syscall.Stat_t); ok {
				installDate = stat.Ctim.Sec
			} else {
				installDate = info.ModTime().Unix()
			}
		}
		wallpapers[folderName] = WallpaperData{
			ProjectData: &projectData,
			PreviewPath: previewPath,
			InstallDate: installDate,
			FolderPath:  folderPath,
		}
	}
	return wallpapers, nil
}

// ============================
// Tests
// ============================

func TestGetWallpapersCacheHitSkipsProjectRead(t *testing.T) {
	dir := t.TempDir()
	writeTestWallpaper(t, dir, "one", "Alpha", "preview.png")
	setupWallpaperEnv(t, dir)

	wallpapers, err := GetWallpapers()
	if err != nil {
		t.Fatal(err)
	}
	if got := wallpapers["one"].ProjectData.Title; got != "Alpha" {
		t.Fatalf("title = %q, want Alpha", got)
	}

	projectPath := filepath.Join(dir, "one", "project.json")
	info, err := os.Stat(projectPath)
	if err != nil {
		t.Fatal(err)
	}
	replacement := []byte(`{"title":"Bravo","preview":"preview.png","file":"scene.pkg"}`)
	original, err := os.ReadFile(projectPath)
	if err != nil {
		t.Fatal(err)
	}
	if len(replacement) != len(original) {
		t.Fatalf("replacement size %d != original %d", len(replacement), len(original))
	}
	if err := os.WriteFile(projectPath, replacement, 0o644); err != nil {
		t.Fatal(err)
	}
	if err := os.Chtimes(projectPath, info.ModTime(), info.ModTime()); err != nil {
		t.Fatal(err)
	}

	cached, err := GetWallpapers()
	if err != nil {
		t.Fatal(err)
	}
	if got := cached["one"].ProjectData.Title; got != "Alpha" {
		t.Fatalf("title = %q, want cached Alpha", got)
	}
}

func TestGetWallpapersInvalidatesOnProjectChange(t *testing.T) {
	t.Run("mtime", func(t *testing.T) {
		dir := t.TempDir()
		writeTestWallpaper(t, dir, "one", "Alpha", "preview.png")
		setupWallpaperEnv(t, dir)

		if _, err := GetWallpapers(); err != nil {
			t.Fatal(err)
		}

		projectPath := filepath.Join(dir, "one", "project.json")
		info, err := os.Stat(projectPath)
		if err != nil {
			t.Fatal(err)
		}
		replacement := []byte(`{"title":"Bravo","preview":"preview.png","file":"scene.pkg"}`)
		if err := os.WriteFile(projectPath, replacement, 0o644); err != nil {
			t.Fatal(err)
		}
		later := info.ModTime().Add(time.Hour)
		if err := os.Chtimes(projectPath, later, later); err != nil {
			t.Fatal(err)
		}

		wallpapers, err := GetWallpapers()
		if err != nil {
			t.Fatal(err)
		}
		if got := wallpapers["one"].ProjectData.Title; got != "Bravo" {
			t.Fatalf("title = %q, want Bravo", got)
		}
	})

	t.Run("size", func(t *testing.T) {
		dir := t.TempDir()
		writeTestWallpaper(t, dir, "one", "Alpha", "preview.png")
		setupWallpaperEnv(t, dir)

		if _, err := GetWallpapers(); err != nil {
			t.Fatal(err)
		}

		projectPath := filepath.Join(dir, "one", "project.json")
		replacement := []byte(`{"title":"Charlie","preview":"preview.png","file":"scene.pkg"}`)
		if err := os.WriteFile(projectPath, replacement, 0o644); err != nil {
			t.Fatal(err)
		}

		wallpapers, err := GetWallpapers()
		if err != nil {
			t.Fatal(err)
		}
		if got := wallpapers["one"].ProjectData.Title; got != "Charlie" {
			t.Fatalf("title = %q, want Charlie", got)
		}
	})
}

func TestGetWallpapersDropsDeletedFolders(t *testing.T) {
	dir := t.TempDir()
	writeTestWallpaper(t, dir, "keep", "Keep", "preview.png")
	deletedPath := writeTestWallpaper(t, dir, "gone", "Gone", "preview.png")
	setupWallpaperEnv(t, dir)

	if _, err := GetWallpapers(); err != nil {
		t.Fatal(err)
	}
	if err := os.RemoveAll(deletedPath); err != nil {
		t.Fatal(err)
	}

	wallpapers, err := GetWallpapers()
	if err != nil {
		t.Fatal(err)
	}
	if _, ok := wallpapers["gone"]; ok {
		t.Fatal("deleted wallpaper still returned")
	}

	cache := readCacheFile(t)
	if _, ok := cache.Entries[deletedPath]; ok {
		t.Fatalf("cache still has deleted folder %s", deletedPath)
	}
	if len(cache.Entries) != 1 {
		t.Fatalf("cache entries = %d, want 1", len(cache.Entries))
	}
}

func TestGetWallpapersIgnoresCorruptCache(t *testing.T) {
	dir := t.TempDir()
	writeTestWallpaper(t, dir, "one", "Alpha", "preview.png")
	setupWallpaperEnv(t, dir)

	if err := os.MkdirAll(filepath.Dir(wallpaperCachePath()), 0o755); err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(wallpaperCachePath(), []byte("{not json"), 0o644); err != nil {
		t.Fatal(err)
	}

	wallpapers, err := GetWallpapers()
	if err != nil {
		t.Fatal(err)
	}
	if got := wallpapers["one"].ProjectData.Title; got != "Alpha" {
		t.Fatalf("title = %q, want Alpha", got)
	}

	cache := readCacheFile(t)
	if cache.Version != wallpaperCacheVersion {
		t.Fatalf("cache version = %d, want %d", cache.Version, wallpaperCacheVersion)
	}
	if len(cache.Entries) != 1 {
		t.Fatalf("cache entries = %d, want 1", len(cache.Entries))
	}
}

func TestGetWallpapersParallelMatchesSerial(t *testing.T) {
	dir := t.TempDir()
	for index := range 25 {
		writeTestWallpaper(t, dir, fmt.Sprintf("folder-%02d", index), fmt.Sprintf("Title %02d", index), "preview.png")
	}
	setupWallpaperEnv(t, dir)

	parallel, err := GetWallpapers()
	if err != nil {
		t.Fatal(err)
	}
	serial, err := serialScan(dir)
	if err != nil {
		t.Fatal(err)
	}

	if !reflect.DeepEqual(parallel, serial) {
		t.Fatalf("parallel result differs from serial\ngot:  %#v\nwant: %#v", parallel, serial)
	}
}

func TestAttachThumbnailsUsesCachedGifInfo(t *testing.T) {
	dir := t.TempDir()
	folderPath := writeTestWallpaper(t, dir, "gif", "Gif", "preview.gif")
	writeTestGIF(t, filepath.Join(folderPath, "preview.gif"))
	setupWallpaperEnv(t, dir)
	t.Setenv("XDG_CACHE_HOME", t.TempDir())

	wallpapers, err := GetWallpapers()
	if err != nil {
		t.Fatal(err)
	}
	service := NewService(nil, thumbnail.NewQueue(0, func(thumbnail.Ready) {}))
	service.attachThumbnails(wallpapers, 170)

	job, err := thumbnail.NewJob("gif", filepath.Join(folderPath, "preview.gif"), 170)
	if err != nil {
		t.Fatal(err)
	}
	if err := os.MkdirAll(filepath.Dir(job.DstPath), 0o755); err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(job.DstPath, []byte("thumb"), 0o644); err != nil {
		t.Fatal(err)
	}

	gifPath := filepath.Join(folderPath, "preview.gif")
	info, err := os.Stat(gifPath)
	if err != nil {
		t.Fatal(err)
	}
	content, err := os.ReadFile(gifPath)
	if err != nil {
		t.Fatal(err)
	}
	content[0] ^= 0xff
	if err := os.WriteFile(gifPath, content, 0o644); err != nil {
		t.Fatal(err)
	}
	if err := os.Chtimes(gifPath, info.ModTime(), info.ModTime()); err != nil {
		t.Fatal(err)
	}

	cached, err := GetWallpapers()
	if err != nil {
		t.Fatal(err)
	}
	service.attachThumbnails(cached, 170)

	if got, want := cached["gif"].ThumbPath, thumbnail.ProtocolPath(job.DstPath); got != want {
		t.Fatalf("ThumbPath = %q, want %q", got, want)
	}
}
