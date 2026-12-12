package thumbnail

import (
	"encoding/json"
	"image"
	"image/draw"
	"image/gif"
	"image/jpeg"
	"math"
	"os"
)

// ============================
// Config
// ============================

const (
	minTickMs       = 16
	maxTickMs       = 100
	maxStripFrames  = 240
	maxStripDim     = 4096
	stripSuffix     = "-strip.jpg"
	posterSuffix    = "-poster.jpg"
	stripMetaSuffix = "-strip.json"
	tempJPEGPattern = ".tmp-*.jpg"
	tempJSONPattern = ".tmp-*.json"
	hundredthsToMs  = 10
	jpegQuality     = 85
)

// ============================
// Types
// ============================

// StripMetadata is the sidecar JSON describing one strip image.
type StripMetadata struct {
	FrameWidth      int `json:"frameWidth"`
	FrameHeight     int `json:"frameHeight"`
	Cols            int `json:"cols"`
	Rows            int `json:"rows"`
	FrameCount      int `json:"frameCount"`
	FrameDurationMs int `json:"frameDurationMs"`
	TotalDurationMs int `json:"totalDurationMs"`
	LoopCount       int `json:"loopCount"`
}

// ============================
// Helpers
// ============================

func clampInt(value, low, high int) int {
	return max(low, min(value, high))
}

func ceilDiv(a, b int) int {
	return (a + b - 1) / b
}

func ceilSqrt(n int) int {
	root := int(math.Ceil(math.Sqrt(float64(n))))
	for root*root < n {
		root++
	}
	for root > 1 && (root-1)*(root-1) >= n {
		root--
	}
	return root
}

// StripPaths derives the strip, poster and metadata paths from the cache base path.
func StripPaths(dstPath string) (stripPath, posterPath, metaPath string) {
	return dstPath + stripSuffix, dstPath + posterSuffix, dstPath + stripMetaSuffix
}

// ReadStripMetadata reads the sidecar JSON at metaPath.
func ReadStripMetadata(metaPath string) (StripMetadata, error) {
	data, err := os.ReadFile(metaPath)
	if err != nil {
		return StripMetadata{}, err
	}
	var meta StripMetadata
	if err := json.Unmarshal(data, &meta); err != nil {
		return StripMetadata{}, err
	}
	return meta, nil
}

// readyForJob builds the Ready report for a job, adding strip fields only when the
// strip and poster files exist and their sidecar metadata is valid.
func readyForJob(job Job) Ready {
	ready := Ready{ID: job.ID}
	stripPath, posterPath, metaPath := StripPaths(job.DstPath)
	if _, err := os.Stat(stripPath); err != nil {
		return ready
	}
	if _, err := os.Stat(posterPath); err != nil {
		return ready
	}
	meta, err := ReadStripMetadata(metaPath)
	if err != nil {
		return ready
	}
	if meta.FrameWidth <= 0 || meta.FrameHeight <= 0 || meta.Cols <= 0 || meta.FrameCount <= 0 || meta.FrameDurationMs <= 0 {
		return ready
	}
	ready.StripPath = ProtocolPath(stripPath)
	ready.PosterPath = ProtocolPath(posterPath)
	ready.StripFrameWidth = meta.FrameWidth
	ready.StripFrameHeight = meta.FrameHeight
	ready.StripCols = meta.Cols
	ready.StripFrameCount = meta.FrameCount
	ready.StripFrameDurationMs = meta.FrameDurationMs
	ready.StripLoopCount = meta.LoopCount
	return ready
}

func normalizedDelays(src *gif.GIF) []int {
	delays := make([]int, len(src.Image))
	for i := range delays {
		if i < len(src.Delay) {
			delays[i] = src.Delay[i]
		}
	}
	return delays
}

// uniformSchedule samples frames at a fixed tick, clamped to [minTickMs, maxTickMs] around the average frame delay.
// Sample k is the source frame active at k*tickMs by cumulative delay; count is clamped to maxStripFrames.
func uniformSchedule(src *gif.GIF) (samples []int, tickMs int, totalMs int) {
	count := len(src.Image)
	if count == 0 {
		return nil, minTickMs, 0
	}
	starts := make([]int, count+1)
	for i, delay := range normalizedDelays(src) {
		starts[i+1] = starts[i] + frameDelay(delay)*hundredthsToMs
	}
	totalMs = starts[count]
	tickMs = clampInt(int(math.Round(float64(totalMs)/float64(count))), minTickMs, maxTickMs)
	sampleCount := clampInt(int(math.Round(float64(totalMs)/float64(tickMs))), 1, maxStripFrames)

	samples = make([]int, 0, sampleCount)
	index := 0
	for k := range sampleCount {
		at := k * tickMs
		for index+1 < count && at >= starts[index+1] {
			index++
		}
		samples = append(samples, index)
	}
	return samples, tickMs, totalMs
}

// stripLayout picks cols deterministically: start at ceil(sqrt(count)), then clamp cols into the
// feasible range imposed by maxStripDim on both axes (maxCols=4096/frameWidth, maxRows=4096/frameHeight,
// minCols=ceil(count/maxRows)), so both strip dimensions fit whenever a grid of that frame size can.
// If no grid fits (count > maxCols*maxRows), fall back to maxCols, keeping width within the limit and minimizing height.
func stripLayout(count, frameWidth, frameHeight int) (cols, rows int) {
	if count <= 0 || frameWidth <= 0 || frameHeight <= 0 {
		return 0, 0
	}
	cols = ceilSqrt(count)
	maxCols := max(1, maxStripDim/frameWidth)
	maxRows := max(1, maxStripDim/frameHeight)
	minCols := ceilDiv(count, maxRows)
	if minCols > maxCols {
		cols = maxCols
	} else {
		cols = clampInt(cols, minCols, maxCols)
	}
	return cols, ceilDiv(count, cols)
}

// ============================
// Main logic
// ============================

// buildStrip packs uniformly sampled frames into one grid image; poster is the first sampled frame.
// TotalDurationMs is the strip playback duration (frameCount * frameDurationMs), which approximates the source duration unless the frame cap applies.
func buildStrip(src *gif.GIF, thumbSize int) (strip *image.RGBA, poster *image.RGBA, meta StripMetadata, err error) {
	if len(src.Image) == 0 {
		return nil, nil, StripMetadata{}, errNoFrames
	}

	width, height := src.Config.Width, src.Config.Height
	outSize := OutputSize(width, height, thumbSize)
	outWidth, outHeight := scaledSize(width, height, outSize)
	samples, tickMs, _ := uniformSchedule(src)
	cols, rows := stripLayout(len(samples), outWidth, outHeight)

	strip = image.NewRGBA(image.Rect(0, 0, cols*outWidth, rows*outHeight))
	next := 0
	walkComposed(src, func(index int, canvas *image.RGBA) {
		for next < len(samples) && samples[next] == index {
			scaled := scaleCanvas(canvas, outWidth, outHeight)
			col, row := next%cols, next/cols
			dest := image.Rect(col*outWidth, row*outHeight, (col+1)*outWidth, (row+1)*outHeight)
			draw.Draw(strip, dest, scaled, scaled.Bounds().Min, draw.Src)
			if next == 0 {
				poster = cloneRGBA(scaled)
			}
			next++
		}
	})
	if poster == nil {
		return nil, nil, StripMetadata{}, errNoFrames
	}

	meta = StripMetadata{
		FrameWidth:      outWidth,
		FrameHeight:     outHeight,
		Cols:            cols,
		Rows:            rows,
		FrameCount:      len(samples),
		FrameDurationMs: tickMs,
		TotalDurationMs: len(samples) * tickMs,
		LoopCount:       src.LoopCount,
	}
	return strip, poster, meta, nil
}

// flattenOnBlack composites img over opaque black so transparent pixels encode as black.
func flattenOnBlack(img *image.RGBA) *image.RGBA {
	flat := image.NewRGBA(img.Bounds())
	draw.Draw(flat, flat.Bounds(), image.Black, image.Point{}, draw.Src)
	draw.Draw(flat, flat.Bounds(), img, img.Bounds().Min, draw.Over)
	return flat
}

func encodeJPEG(temp *os.File, img *image.RGBA) error {
	return jpeg.Encode(temp, flattenOnBlack(img), &jpeg.Options{Quality: jpegQuality})
}

func writeStripArtifacts(job Job, src *gif.GIF) error {
	strip, poster, meta, err := buildStrip(src, job.OutSize)
	if err != nil {
		return err
	}
	stripPath, posterPath, metaPath := StripPaths(job.DstPath)

	if err := writeFileAtomic(stripPath, tempJPEGPattern, func(temp *os.File) error {
		return encodeJPEG(temp, strip)
	}); err != nil {
		return err
	}
	if err := writeFileAtomic(posterPath, tempJPEGPattern, func(temp *os.File) error {
		return encodeJPEG(temp, poster)
	}); err != nil {
		return err
	}
	data, err := json.Marshal(meta)
	if err != nil {
		return err
	}
	return writeFileAtomic(metaPath, tempJSONPattern, func(temp *os.File) error {
		_, err := temp.Write(data)
		return err
	})
}
