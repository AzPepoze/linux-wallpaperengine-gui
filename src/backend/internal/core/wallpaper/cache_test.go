package wallpaper

import (
	"encoding/json"
	"fmt"
	"maps"
	"os"
	"path/filepath"
	"reflect"
	"syscall"
	"testing"
	"time"

	"linux-wallpaperengine-gui/src/backend/internal/config"
	"linux-wallpaperengine-gui/src/backend/internal/core/thumbnail"
	"linux-wallpaperengine-gui/src/backend/internal/platform/process"
	"linux-wallpaperengine-gui/src/backend/internal/testutil"
)

func TestMain(m *testing.M) {
	os.Exit(testutil.RunMain(m, config.InitPaths))
}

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
	conf.CustomExecutableLocation = filepath.Join(base, "missing-engine")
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

func writeTestProject(t *testing.T, baseDir, folderName, project string) string {
	t.Helper()
	folderPath := filepath.Join(baseDir, folderName)
	if err := os.MkdirAll(folderPath, 0o755); err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(filepath.Join(folderPath, "project.json"), []byte(project), 0o644); err != nil {
		t.Fatal(err)
	}
	return folderPath
}

func loadWallpapersJSON(t *testing.T, service *Service) []byte {
	t.Helper()
	result, err := service.LoadWallpapers()
	if err != nil {
		t.Fatalf("LoadWallpapers: %v", err)
	}
	wallpapers := make(map[string]WallpaperListItem)
	err = service.StreamWallpapers(110, func(batch map[string]WallpaperData) error {
		maps.Copy(wallpapers, ListItems(batch))
		return nil
	})
	if err != nil {
		t.Fatalf("StreamWallpapers: %v", err)
	}
	result["wallpapers"] = wallpapers
	service.WaitForApplies()
	data, err := json.Marshal(result)
	if err != nil {
		t.Fatalf("marshal load result: %v", err)
	}
	return data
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

func TestLoadWallpapersMatchesUncached(t *testing.T) {
	dir := t.TempDir()
	gifDir := writeTestProject(t, dir, "gif-scene", `{"title":"Gif Scene","description":"animated","file":"scene.pkg","preview":"preview.gif","type":"Scene","tags":["Anime","Nature"],"contentrating":"Everyone","workshopid":922746215,"general":{"properties":{"schemecolor":{"value":"1 1 1"}}}}`)
	writeTestGIF(t, filepath.Join(gifDir, "preview.gif"))
	writeTestProject(t, dir, "video", `{"title":"Video Wallpaper","file":"video.mp4","preview":"preview.jpg","type":"Video"}`)
	writeTestProject(t, dir, "plain", `{"title":"Plain Scene","file":"scene.pkg","preview":"preview.png","type":"Scene"}`)
	setupWallpaperEnv(t, dir)

	t.Setenv("XDG_CACHE_HOME", t.TempDir())
	job, err := thumbnail.NewJob("gif-scene", filepath.Join(gifDir, "preview.gif"), 110)
	if err != nil {
		t.Fatal(err)
	}
	if err := os.MkdirAll(filepath.Dir(job.DstPath), 0o755); err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(job.DstPath, []byte("thumb"), 0o644); err != nil {
		t.Fatal(err)
	}

	service := NewService(process.NewManager(), thumbnail.NewQueue(0, func(thumbnail.Ready) {}))

	uncached := loadWallpapersJSON(t, service)
	reloaded := loadWallpapersJSON(t, service)
	if string(uncached) != string(reloaded) {
		t.Fatalf("cached load differs from uncached\nuncached: %s\nreloaded: %s", uncached, reloaded)
	}

	projectPath := filepath.Join(gifDir, "project.json")
	replacement := `{"title":"Gif Scene Renamed","description":"animated","file":"scene.pkg","preview":"preview.gif","type":"Scene","tags":["Anime","Nature"],"contentrating":"Everyone","workshopid":922746215,"general":{"properties":{"schemecolor":{"value":"1 1 1"}}}}`
	if err := os.WriteFile(projectPath, []byte(replacement), 0o644); err != nil {
		t.Fatal(err)
	}
	later := time.Now().Add(time.Hour)
	if err := os.Chtimes(projectPath, later, later); err != nil {
		t.Fatal(err)
	}

	changedWithCache := loadWallpapersJSON(t, service)
	if err := os.Remove(wallpaperCachePath()); err != nil {
		t.Fatal(err)
	}
	changedUncached := loadWallpapersJSON(t, service)
	if string(changedWithCache) != string(changedUncached) {
		t.Fatalf("cached load after project change differs from uncached\ncached:   %s\nuncached: %s", changedWithCache, changedUncached)
	}
}

func TestAttachThumbnailsUsesCachedThumbInfo(t *testing.T) {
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

	cached, err := GetWallpapers()
	if err != nil {
		t.Fatal(err)
	}
	service.attachThumbnails(cached, 170)

	if got, want := cached["gif"].ThumbPath, thumbnail.ProtocolPath(job.DstPath); got != want {
		t.Fatalf("ThumbPath = %q, want %q", got, want)
	}
}
