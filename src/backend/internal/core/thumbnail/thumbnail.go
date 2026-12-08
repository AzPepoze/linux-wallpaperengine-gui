package thumbnail

import (
	"fmt"
	"image"
	"image/gif"
	"os"
	"path/filepath"
	"strconv"
	"strings"
)

// ============================
// Config
// ============================

const (
	cacheAppDir    = "linux-wallpaperengine-gui"
	thumbsDir      = "thumbs"
	gifExtension   = ".gif"
	protocolScheme = "wallpaper://"
)

// ============================
// Types
// ============================

type Job struct {
	ID      string
	SrcPath string
	DstPath string
	OutSize int
}

type Ready struct {
	ID        string `json:"id"`
	ThumbPath string `json:"thumbPath"`
}

// ============================
// Helpers
// ============================

// OutputSize returns the longer side of the thumbnail, never above the source size.
func OutputSize(srcWidth, srcHeight, thumbSize int) int {
	return min(thumbSize, max(srcWidth, srcHeight))
}

// NewJob builds the job for one GIF, reading only its header for the size.
func NewJob(id, srcPath string, thumbSize int) (Job, error) {
	info, err := os.Stat(srcPath)
	if err != nil {
		return Job{}, err
	}
	config, err := decodeConfig(srcPath)
	if err != nil {
		return Job{}, err
	}
	outSize := OutputSize(config.Width, config.Height, thumbSize)
	cacheDir, err := thumbsCacheDir()
	if err != nil {
		return Job{}, err
	}
	name := fmt.Sprintf("%s-%d-%d%s", id, info.ModTime().Unix(), outSize, gifExtension)
	return Job{ID: id, SrcPath: srcPath, DstPath: filepath.Join(cacheDir, name), OutSize: outSize}, nil
}

// Exists reports whether the job's thumbnail is already cached.
func Exists(job Job) bool {
	_, err := os.Stat(job.DstPath)
	return err == nil
}

// ProtocolPath turns a file path into the wallpaper:// URL used by the UI.
func ProtocolPath(path string) string {
	return protocolScheme + path
}

func thumbsCacheDir() (string, error) {
	base, err := os.UserCacheDir()
	if err != nil {
		return "", err
	}
	return filepath.Join(base, cacheAppDir, thumbsDir), nil
}

func decodeConfig(path string) (image.Config, error) {
	file, err := os.Open(path)
	if err != nil {
		return image.Config{}, err
	}
	defer file.Close()
	return gif.DecodeConfig(file)
}

// isOwnedThumb reports whether name is a cache file "<id>-<mtime>-<size>.gif" for this id.
func isOwnedThumb(name, id string) bool {
	prefix := id + "-"
	if !strings.HasPrefix(name, prefix) || !strings.HasSuffix(name, gifExtension) {
		return false
	}
	parts := strings.Split(strings.TrimSuffix(strings.TrimPrefix(name, prefix), gifExtension), "-")
	if len(parts) != 2 {
		return false
	}
	for _, part := range parts {
		if _, err := strconv.ParseInt(part, 10, 64); err != nil {
			return false
		}
	}
	return true
}

// removeStaleThumbs deletes older cache files of the same wallpaper after a new one is written.
func removeStaleThumbs(job Job) error {
	dir := filepath.Dir(job.DstPath)
	current := filepath.Base(job.DstPath)
	entries, err := os.ReadDir(dir)
	if err != nil {
		return err
	}
	for _, entry := range entries {
		name := entry.Name()
		if name == current || !isOwnedThumb(name, job.ID) {
			continue
		}
		if err := os.Remove(filepath.Join(dir, name)); err != nil {
			return err
		}
	}
	return nil
}
