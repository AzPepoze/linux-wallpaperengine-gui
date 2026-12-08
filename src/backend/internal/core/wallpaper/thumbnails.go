package wallpaper

import (
	"path/filepath"
	"strings"

	"linux-wallpaperengine-gui/src/backend/internal/core/thumbnail"
	"linux-wallpaperengine-gui/src/backend/internal/logger"
)

// attachThumbnails sets ThumbPath for GIF previews with a cached thumbnail and queues the rest.
func (service *Service) attachThumbnails(wallpapers map[string]WallpaperData, thumbSize int) {
	if thumbSize <= 0 || service.thumbnails == nil {
		return
	}
	for folderName, data := range wallpapers {
		if data.ProjectData == nil || data.ProjectData.Preview == "" {
			continue
		}
		previewPath := filepath.Join(data.FolderPath, data.ProjectData.Preview)
		if !strings.EqualFold(filepath.Ext(previewPath), ".gif") {
			continue
		}
		job, err := thumbnail.NewJob(folderName, previewPath, thumbSize)
		if err != nil {
			logger.Printf("Skipping thumbnail for %s: %v", folderName, err)
			continue
		}
		if thumbnail.Exists(job) {
			data.ThumbPath = thumbnail.ProtocolPath(job.DstPath)
			wallpapers[folderName] = data
			continue
		}
		service.thumbnails.Enqueue(job)
	}
}
