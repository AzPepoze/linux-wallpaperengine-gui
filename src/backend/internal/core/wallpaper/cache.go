package wallpaper

import (
	"encoding/json"
	"os"
	"path/filepath"
	"sync"

	"linux-wallpaperengine-gui/src/backend/internal/config"
	"linux-wallpaperengine-gui/src/backend/internal/logger"
)

// ============================
// Config
// ============================

const (
	wallpaperCacheVersion = 2
	wallpaperCacheName    = "wallpaper-cache.json"
	cacheWorkers          = 8
)

// ============================
// Types
// ============================

type cachedThumb struct {
	ThumbSize  int    `json:"thumbSize"`
	SrcSize    int64  `json:"srcSize"`
	SrcModTime int64  `json:"srcModTime"`
	DstPath    string `json:"dstPath"`
	OutSize    int    `json:"outSize"`
}

type cachedWallpaper struct {
	ProjectSize    int64                `json:"projectSize"`
	ProjectModTime int64                `json:"projectModTime"`
	ProjectData    WallpaperProjectData `json:"projectData"`
	PreviewPath    string               `json:"previewPath"`
	InstallDate    int64                `json:"installDate"`
	Thumb          *cachedThumb         `json:"thumb,omitempty"`
}

type metadataCache struct {
	Version int                        `json:"version"`
	Entries map[string]cachedWallpaper `json:"entries"`
}

// ============================
// Helpers
// ============================

func wallpaperCachePath() string {
	return filepath.Join(filepath.Dir(config.ConfigPath), wallpaperCacheName)
}

func newMetadataCache() *metadataCache {
	return &metadataCache{
		Version: wallpaperCacheVersion,
		Entries: make(map[string]cachedWallpaper),
	}
}

// loadMetadataCache reads the cache, returning a fresh empty one when it is missing, corrupt or from another version.
func loadMetadataCache() *metadataCache {
	path := wallpaperCachePath()
	data, err := os.ReadFile(path)
	if err != nil {
		if !os.IsNotExist(err) {
			logger.Printf("Failed to read wallpaper cache %s: %v", path, err)
		}
		return newMetadataCache()
	}

	cache := &metadataCache{}
	if err := json.Unmarshal(data, cache); err != nil {
		logger.Printf("Ignoring wallpaper cache %s: %v", path, err)
		return newMetadataCache()
	}
	if cache.Version != wallpaperCacheVersion {
		logger.Printf("Ignoring wallpaper cache %s: version %d, want %d", path, cache.Version, wallpaperCacheVersion)
		return newMetadataCache()
	}
	if cache.Entries == nil {
		cache.Entries = make(map[string]cachedWallpaper)
	}
	return cache
}

func (cache *metadataCache) save() {
	path := wallpaperCachePath()
	dir := filepath.Dir(path)
	if err := os.MkdirAll(dir, 0o755); err != nil {
		logger.Printf("Failed to create wallpaper cache directory %s: %v", dir, err)
		return
	}

	data, err := json.Marshal(cache)
	if err != nil {
		logger.Printf("Failed to encode wallpaper cache: %v", err)
		return
	}

	temp, err := os.CreateTemp(dir, ".wallpaper-cache-*.json")
	if err != nil {
		logger.Printf("Failed to create wallpaper cache file: %v", err)
		return
	}
	tempPath := temp.Name()
	defer func() { _ = os.Remove(tempPath) }()

	if _, err := temp.Write(data); err != nil {
		_ = temp.Close()
		logger.Printf("Failed to write wallpaper cache file: %v", err)
		return
	}
	if err := temp.Close(); err != nil {
		logger.Printf("Failed to write wallpaper cache file: %v", err)
		return
	}
	if err := os.Rename(tempPath, path); err != nil {
		logger.Printf("Failed to replace wallpaper cache file: %v", err)
	}
}

// parallelFor runs fn for every index with a bounded worker pool.
func parallelFor(count int, fn func(int)) {
	if count == 0 {
		return
	}
	workers := min(cacheWorkers, count)
	jobs := make(chan int)
	var done sync.WaitGroup
	done.Add(workers)
	for range workers {
		go func() {
			defer done.Done()
			for index := range jobs {
				fn(index)
			}
		}()
	}
	for index := range count {
		jobs <- index
	}
	close(jobs)
	done.Wait()
}
