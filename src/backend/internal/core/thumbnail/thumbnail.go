package thumbnail

import (
	"fmt"
	"image"
	"image/gif"
	"os"
	"path/filepath"
	"regexp"
)

// ============================
// Config
// ============================

const (
	cacheAppDir    = "linux-wallpaperengine-gui"
	thumbsDir      = "thumbs"
	protocolScheme = "wallpaper://"
	cacheVersion   = 5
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
	ID                   string `json:"id"`
	StripPath            string `json:"stripPath,omitempty"`
	PosterPath           string `json:"posterPath,omitempty"`
	StripFrameWidth      int    `json:"stripFrameWidth,omitempty"`
	StripFrameHeight     int    `json:"stripFrameHeight,omitempty"`
	StripCols            int    `json:"stripCols,omitempty"`
	StripFrameCount      int    `json:"stripFrameCount,omitempty"`
	StripFrameDurationMs int    `json:"stripFrameDurationMs,omitempty"`
	// StripLoopCount 0 (infinite) is omitted; a missing key means infinite.
	StripLoopCount int `json:"stripLoopCount,omitempty"`
}

// ============================
// Helpers
// ============================

// OutputSize returns the longer side of the thumbnail, never above the source size.
func OutputSize(srcWidth, srcHeight, thumbSize int) int {
	return min(thumbSize, max(srcWidth, srcHeight))
}

// NewJob builds the job for one GIF, reading only its header for the size. DstPath is the cache base name without an extension; the strip, poster and metadata files add their own suffixes.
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
	name := fmt.Sprintf("%s-%d-%d-v%d", id, info.ModTime().Unix(), outSize, cacheVersion)
	return Job{ID: id, SrcPath: srcPath, DstPath: filepath.Join(cacheDir, name), OutSize: outSize}, nil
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
	defer func() { _ = file.Close() }()
	return gif.DecodeConfig(file)
}

// ownedThumbPattern matches the cache files of id: "<id>-<mtime>-<size>[-v<version>]" plus a known suffix.
// Group 1 is the base name shared by the strip, poster and metadata files.
func ownedThumbPattern(id string) *regexp.Regexp {
	return regexp.MustCompile("^(" + regexp.QuoteMeta(id) + `-\d+-\d+(?:-v\d+)?)(?:` + regexp.QuoteMeta(stripSuffix) + "|" + regexp.QuoteMeta(posterSuffix) + "|" + regexp.QuoteMeta(stripMetaSuffix) + ")$")
}

// removeStaleThumbs deletes older cache files of the same wallpaper after a new one is written.
// Files from older cache formats are left alone.
func removeStaleThumbs(job Job) error {
	dir := filepath.Dir(job.DstPath)
	current := filepath.Base(job.DstPath)
	pattern := ownedThumbPattern(job.ID)
	entries, err := os.ReadDir(dir)
	if err != nil {
		return err
	}
	for _, entry := range entries {
		match := pattern.FindStringSubmatch(entry.Name())
		if match == nil || match[1] == current {
			continue
		}
		if err := os.Remove(filepath.Join(dir, entry.Name())); err != nil {
			return err
		}
	}
	return nil
}
