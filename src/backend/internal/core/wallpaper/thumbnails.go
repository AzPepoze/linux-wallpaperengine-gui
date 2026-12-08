package wallpaper

import (
	"os"
	"path/filepath"
	"sort"
	"strings"

	"linux-wallpaperengine-gui/src/backend/internal/core/thumbnail"
	"linux-wallpaperengine-gui/src/backend/internal/logger"
)

type thumbTarget struct {
	folderName  string
	previewPath string
	folderPath  string
}

type thumbResult struct {
	dstPath    string
	outSize    int
	srcSize    int64
	srcDate    int64
	exists     bool
	ok         bool
	stripPath  string
	posterPath string
	strip      thumbnail.StripMetadata
	hasStrip   bool
}

// attachThumbnails sets ThumbPath for GIF previews with a cached thumbnail and queues the rest.
func (service *Service) attachThumbnails(wallpapers map[string]WallpaperData, thumbSize int) {
	if thumbSize <= 0 || service.thumbnails == nil {
		return
	}

	targets := make([]thumbTarget, 0, len(wallpapers))
	for folderName, data := range wallpapers {
		if data.ProjectData == nil || data.ProjectData.Preview == "" {
			continue
		}
		previewPath := filepath.Join(data.FolderPath, data.ProjectData.Preview)
		if !strings.EqualFold(filepath.Ext(previewPath), ".gif") {
			continue
		}
		targets = append(targets, thumbTarget{
			folderName:  folderName,
			previewPath: previewPath,
			folderPath:  data.FolderPath,
		})
	}
	sort.Slice(targets, func(i, j int) bool { return targets[i].folderName < targets[j].folderName })

	cache := loadMetadataCache()
	results := make([]thumbResult, len(targets))
	parallelFor(len(targets), func(index int) {
		results[index] = readThumbnail(targets[index], thumbSize, cache)
	})

	changed := false
	for index, target := range targets {
		result := results[index]
		if !result.ok {
			continue
		}

		data := wallpapers[target.folderName]
		if result.exists {
			data.ThumbPath = thumbnail.ProtocolPath(result.dstPath)
			if result.hasStrip {
				data.StripPath = thumbnail.ProtocolPath(result.stripPath)
				data.PosterPath = thumbnail.ProtocolPath(result.posterPath)
				data.StripFrameWidth = result.strip.FrameWidth
				data.StripFrameHeight = result.strip.FrameHeight
				data.StripCols = result.strip.Cols
				data.StripFrameCount = result.strip.FrameCount
				data.StripFrameDurationMs = result.strip.FrameDurationMs
				data.StripLoopCount = result.strip.LoopCount
			}
			wallpapers[target.folderName] = data
		}
		// Missing strips regenerate alongside the GIF thumb.
		if !result.exists || !result.hasStrip {
			service.thumbnails.Enqueue(thumbnail.Job{
				ID:      target.folderName,
				SrcPath: target.previewPath,
				DstPath: result.dstPath,
				OutSize: result.outSize,
			})
		}

		entry, ok := cache.Entries[target.folderPath]
		if !ok {
			continue
		}
		thumb := cachedThumb{
			ThumbSize:  thumbSize,
			SrcSize:    result.srcSize,
			SrcModTime: result.srcDate,
			DstPath:    result.dstPath,
			OutSize:    result.outSize,
		}
		if entry.Thumb != nil && *entry.Thumb == thumb {
			continue
		}
		entry.Thumb = &thumb
		cache.Entries[target.folderPath] = entry
		changed = true
	}

	if changed {
		cache.save()
	}
}

func readThumbnail(target thumbTarget, thumbSize int, cache *metadataCache) thumbResult {
	info, err := os.Stat(target.previewPath)
	if err != nil {
		logger.Printf("Skipping thumbnail for %s: %v", target.folderName, err)
		return thumbResult{}
	}

	job, err := thumbnail.NewJob(target.folderName, target.previewPath, thumbSize)
	if err != nil {
		logger.Printf("Skipping thumbnail for %s: %v", target.folderName, err)
		return thumbResult{}
	}

	var result thumbResult
	if entry, ok := cache.Entries[target.folderPath]; ok && entry.Thumb != nil &&
		entry.Thumb.DstPath == job.DstPath &&
		entry.Thumb.ThumbSize == thumbSize &&
		entry.Thumb.SrcSize == info.Size() &&
		entry.Thumb.SrcModTime == info.ModTime().UnixNano() {
		result = thumbResult{
			dstPath: entry.Thumb.DstPath,
			outSize: entry.Thumb.OutSize,
			srcSize: info.Size(),
			srcDate: info.ModTime().UnixNano(),
			exists:  thumbnail.Exists(thumbnail.Job{DstPath: entry.Thumb.DstPath}),
			ok:      true,
		}
	} else {
		result = thumbResult{
			dstPath: job.DstPath,
			outSize: job.OutSize,
			srcSize: info.Size(),
			srcDate: info.ModTime().UnixNano(),
			exists:  thumbnail.Exists(job),
			ok:      true,
		}
	}
	// Strip fields come from the files on every load, never from the metadata cache.
	readStripArtifacts(&result)
	return result
}

func readStripArtifacts(result *thumbResult) {
	if !result.exists {
		return
	}
	stripPath, posterPath, metaPath := thumbnail.StripPaths(result.dstPath)
	if !fileExists(stripPath) || !fileExists(posterPath) {
		return
	}
	meta, err := thumbnail.ReadStripMetadata(metaPath)
	if err != nil {
		logger.Printf("Skipping strip metadata for %s: %v", result.dstPath, err)
		return
	}
	if meta.FrameWidth <= 0 || meta.FrameHeight <= 0 || meta.Cols <= 0 || meta.FrameCount <= 0 || meta.FrameDurationMs <= 0 {
		return
	}
	result.stripPath = stripPath
	result.posterPath = posterPath
	result.strip = meta
	result.hasStrip = true
}

func fileExists(path string) bool {
	_, err := os.Stat(path)
	return err == nil
}
