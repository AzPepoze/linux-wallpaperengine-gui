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
	"time"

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
	defer func() { _ = file.Close() }()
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

func testStripMetadata() thumbnail.StripMetadata {
	return thumbnail.StripMetadata{
		FrameWidth:      64,
		FrameHeight:     64,
		Cols:            3,
		Rows:            3,
		FrameCount:      7,
		FrameDurationMs: 33,
		TotalDurationMs: 231,
		LoopCount:       -1,
	}
}

func writeStripFiles(t *testing.T, dstPath string, meta thumbnail.StripMetadata) (stripPath, posterPath string) {
	t.Helper()
	stripPath, posterPath, metaPath := thumbnail.StripPaths(dstPath)
	if err := os.MkdirAll(filepath.Dir(stripPath), 0o755); err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(stripPath, []byte("strip"), 0o644); err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(posterPath, []byte("poster"), 0o644); err != nil {
		t.Fatal(err)
	}
	data, err := json.Marshal(meta)
	if err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(metaPath, data, 0o644); err != nil {
		t.Fatal(err)
	}
	return stripPath, posterPath
}

func TestAttachThumbnailsPopulatesStripWhenPresent(t *testing.T) {
	t.Setenv("XDG_CACHE_HOME", t.TempDir())

	wallpaper := wallpaperWithPreview(t, "stripped", "preview.gif")
	job, err := thumbnail.NewJob("stripped", filepath.Join(wallpaper.FolderPath, "preview.gif"), 170)
	if err != nil {
		t.Fatalf("NewJob: %v", err)
	}
	if err := os.MkdirAll(filepath.Dir(job.DstPath), 0o755); err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(job.DstPath, []byte("thumb"), 0o644); err != nil {
		t.Fatal(err)
	}
	meta := testStripMetadata()
	stripPath, posterPath := writeStripFiles(t, job.DstPath, meta)

	wallpapers := map[string]WallpaperData{"stripped": wallpaper}
	service := NewService(nil, thumbnail.NewQueue(0, func(thumbnail.Ready) {}))
	service.attachThumbnails(wallpapers, 170)

	got := wallpapers["stripped"]
	if got.ThumbPath != thumbnail.ProtocolPath(job.DstPath) {
		t.Fatalf("ThumbPath = %q, want %q", got.ThumbPath, thumbnail.ProtocolPath(job.DstPath))
	}
	if got.StripPath != thumbnail.ProtocolPath(stripPath) {
		t.Fatalf("StripPath = %q, want %q", got.StripPath, thumbnail.ProtocolPath(stripPath))
	}
	if got.PosterPath != thumbnail.ProtocolPath(posterPath) {
		t.Fatalf("PosterPath = %q, want %q", got.PosterPath, thumbnail.ProtocolPath(posterPath))
	}
	if got.StripFrameWidth != meta.FrameWidth || got.StripFrameHeight != meta.FrameHeight || got.StripCols != meta.Cols || got.StripFrameCount != meta.FrameCount || got.StripFrameDurationMs != meta.FrameDurationMs || got.StripLoopCount != meta.LoopCount {
		t.Fatalf("strip fields = %+v, want meta %+v", got, meta)
	}
}

func TestAttachThumbnailsMissingStripKeepsGIFAndEnqueues(t *testing.T) {
	t.Setenv("XDG_CACHE_HOME", t.TempDir())

	wallpaper := wallpaperWithPreview(t, "missingstrip", "preview.gif")
	job, err := thumbnail.NewJob("missingstrip", filepath.Join(wallpaper.FolderPath, "preview.gif"), 170)
	if err != nil {
		t.Fatalf("NewJob: %v", err)
	}
	if err := os.MkdirAll(filepath.Dir(job.DstPath), 0o755); err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(job.DstPath, []byte("thumb"), 0o644); err != nil {
		t.Fatal(err)
	}

	ready := make(chan thumbnail.Ready, 1)
	service := NewService(nil, thumbnail.NewQueue(1, func(r thumbnail.Ready) { ready <- r }))
	wallpapers := map[string]WallpaperData{"missingstrip": wallpaper}
	service.attachThumbnails(wallpapers, 170)

	got := wallpapers["missingstrip"]
	if got.ThumbPath != thumbnail.ProtocolPath(job.DstPath) {
		t.Fatalf("ThumbPath = %q, want %q", got.ThumbPath, thumbnail.ProtocolPath(job.DstPath))
	}
	if got.StripPath != "" || got.PosterPath != "" || got.StripFrameCount != 0 {
		t.Fatalf("strip fields = %+v, want empty", got)
	}

	select {
	case r := <-ready:
		if r.ID != "missingstrip" {
			t.Fatalf("ready = %+v, want missingstrip", r)
		}
	case <-time.After(10 * time.Second):
		t.Fatal("expected missing-strip regeneration to be enqueued")
	}
	stripPath, _, metaPath := thumbnail.StripPaths(job.DstPath)
	if _, err := os.Stat(stripPath); err != nil {
		t.Fatalf("strip missing after regeneration: %v", err)
	}
	if _, err := os.Stat(metaPath); err != nil {
		t.Fatalf("strip metadata missing after regeneration: %v", err)
	}
}

func TestReadThumbnailDerivesStripFromFilesNotCache(t *testing.T) {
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
	if err := os.MkdirAll(filepath.Dir(job.DstPath), 0o755); err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(job.DstPath, []byte("thumb"), 0o644); err != nil {
		t.Fatal(err)
	}

	cache := &metadataCache{
		Version: wallpaperCacheVersion,
		Entries: map[string]cachedWallpaper{
			wallpaper.FolderPath: {Thumb: &cachedThumb{
				ThumbSize:  170,
				SrcSize:    info.Size(),
				SrcModTime: info.ModTime().UnixNano(),
				DstPath:    job.DstPath,
				OutSize:    job.OutSize,
			}},
		},
	}
	target := thumbTarget{folderName: "gif", previewPath: previewPath, folderPath: wallpaper.FolderPath}

	result := readThumbnail(target, 170, cache)
	if !result.exists || result.hasStrip {
		t.Fatalf("without strip files: exists=%v hasStrip=%v, want true false", result.exists, result.hasStrip)
	}

	meta := testStripMetadata()
	stripPath, _ := writeStripFiles(t, job.DstPath, meta)
	result = readThumbnail(target, 170, cache)
	if !result.hasStrip || result.strip != meta || result.stripPath != stripPath {
		t.Fatalf("with strip files: hasStrip=%v strip=%+v path=%q, want %+v at %q", result.hasStrip, result.strip, result.stripPath, meta, stripPath)
	}
}

func TestStripFieldsOmittedWhenEmpty(t *testing.T) {
	data, err := json.Marshal(WallpaperData{})
	if err != nil {
		t.Fatal(err)
	}
	for _, field := range []string{"stripPath", "posterPath", "stripFrameWidth", "stripFrameHeight", "stripCols", "stripFrameCount", "stripFrameDurationMs", "stripLoopCount"} {
		if strings.Contains(string(data), field) {
			t.Fatalf("JSON contains %s: %s", field, data)
		}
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
