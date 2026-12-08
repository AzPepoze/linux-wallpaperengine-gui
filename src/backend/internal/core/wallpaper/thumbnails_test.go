package wallpaper

import (
	"encoding/json"
	"image"
	"image/color"
	"image/gif"
	"os"
	"path/filepath"
	"strings"
	"testing"

	"linux-wallpaperengine-gui/src/backend/internal/core/thumbnail"
)

// ============================
// Helpers
// ============================

func writeTestGIF(t *testing.T, path string) {
	t.Helper()
	palette := color.Palette{color.RGBA{0, 0, 255, 255}}
	src := &gif.GIF{
		Config: image.Config{Width: 64, Height: 64},
		Image:  []*image.Paletted{image.NewPaletted(image.Rect(0, 0, 64, 64), palette)},
		Delay:  []int{10},
	}
	file, err := os.Create(path)
	if err != nil {
		t.Fatal(err)
	}
	defer file.Close()
	if err := gif.EncodeAll(file, src); err != nil {
		t.Fatal(err)
	}
}

func wallpaperWithPreview(t *testing.T, folderName, preview string) WallpaperData {
	t.Helper()
	folder := filepath.Join(t.TempDir(), folderName)
	if err := os.MkdirAll(folder, 0o755); err != nil {
		t.Fatal(err)
	}
	if strings.HasSuffix(preview, ".gif") {
		writeTestGIF(t, filepath.Join(folder, preview))
	}
	return WallpaperData{
		ProjectData: &WallpaperProjectData{Preview: preview},
		FolderPath:  folder,
	}
}

// ============================
// Tests
// ============================

func TestAttachThumbnailsSetsPathOnlyWhenCached(t *testing.T) {
	t.Setenv("XDG_CACHE_HOME", t.TempDir())

	cached := wallpaperWithPreview(t, "cached", "preview.gif")
	cachedJob, err := thumbnail.NewJob("cached", filepath.Join(cached.FolderPath, "preview.gif"), 170)
	if err != nil {
		t.Fatalf("NewJob: %v", err)
	}
	if err := os.MkdirAll(filepath.Dir(cachedJob.DstPath), 0o755); err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(cachedJob.DstPath, []byte("thumb"), 0o644); err != nil {
		t.Fatal(err)
	}

	uncached := wallpaperWithPreview(t, "uncached", "preview.gif")
	static := wallpaperWithPreview(t, "static", "preview.png")

	wallpapers := map[string]WallpaperData{
		"cached":   cached,
		"uncached": uncached,
		"static":   static,
	}
	service := NewService(nil, thumbnail.NewQueue(0, func(thumbnail.Ready) {}))
	service.attachThumbnails(wallpapers, 170)

	if got, want := wallpapers["cached"].ThumbPath, thumbnail.ProtocolPath(cachedJob.DstPath); got != want {
		t.Fatalf("cached ThumbPath = %q, want %q", got, want)
	}
	if wallpapers["uncached"].ThumbPath != "" {
		t.Fatalf("uncached ThumbPath = %q, want empty", wallpapers["uncached"].ThumbPath)
	}
	if wallpapers["static"].ThumbPath != "" {
		t.Fatalf("non-GIF ThumbPath = %q, want empty", wallpapers["static"].ThumbPath)
	}
}

func TestAttachThumbnailsDisabledWithZeroSize(t *testing.T) {
	t.Setenv("XDG_CACHE_HOME", t.TempDir())
	wallpapers := map[string]WallpaperData{"gif": wallpaperWithPreview(t, "gif", "preview.gif")}

	service := NewService(nil, thumbnail.NewQueue(0, func(thumbnail.Ready) {}))
	service.attachThumbnails(wallpapers, 0)

	if wallpapers["gif"].ThumbPath != "" {
		t.Fatalf("ThumbPath = %q with thumbSize 0", wallpapers["gif"].ThumbPath)
	}
}

func TestReadThumbnailIgnoresStaleCachedDstPath(t *testing.T) {
	t.Setenv("XDG_CACHE_HOME", t.TempDir())
	wallpaper := wallpaperWithPreview(t, "gif", "preview.gif")
	previewPath := filepath.Join(wallpaper.FolderPath, "preview.gif")
	info, err := os.Stat(previewPath)
	if err != nil {
		t.Fatal(err)
	}
	job, err := thumbnail.NewJob("gif", previewPath, 170)
	if err != nil {
		t.Fatalf("NewJob: %v", err)
	}
	stalePath := filepath.Join(filepath.Dir(job.DstPath), "gif-stale.gif")
	if err := os.MkdirAll(filepath.Dir(stalePath), 0o755); err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(stalePath, []byte("old thumb"), 0o644); err != nil {
		t.Fatal(err)
	}

	cache := &metadataCache{
		Version: wallpaperCacheVersion,
		Entries: map[string]cachedWallpaper{
			wallpaper.FolderPath: {Thumb: &cachedThumb{
				ThumbSize:  170,
				SrcSize:    info.Size(),
				SrcModTime: info.ModTime().UnixNano(),
				DstPath:    stalePath,
				OutSize:    job.OutSize,
			}},
		},
	}
	target := thumbTarget{folderName: "gif", previewPath: previewPath, folderPath: wallpaper.FolderPath}
	result := readThumbnail(target, 170, cache)

	if !result.ok {
		t.Fatal("readThumbnail ok = false, want true")
	}
	if result.dstPath != job.DstPath {
		t.Fatalf("dstPath = %s, want fresh %s", result.dstPath, job.DstPath)
	}
	if result.exists {
		t.Fatal("exists = true for fresh path that was not created, want false")
	}
}

func TestThumbPathOmittedWhenEmpty(t *testing.T) {
	data, err := json.Marshal(WallpaperData{})
	if err != nil {
		t.Fatal(err)
	}
	if strings.Contains(string(data), "thumbPath") {
		t.Fatalf("JSON contains thumbPath: %s", data)
	}
}
