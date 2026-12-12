package thumbnail

import (
	"encoding/json"
	"image"
	"image/color"
	"image/gif"
	"image/jpeg"
	"os"
	"path/filepath"
	"reflect"
	"strings"
	"testing"
)

// ============================
// Helpers
// ============================

func distinctColors(count int) []color.Color {
	colors := make([]color.Color, count)
	for i := range colors {
		colors[i] = color.RGBA{uint8(i * 25), uint8(255 - i*25), uint8(i * 10), 255}
	}
	return colors
}

func distinctGIF(colors []color.Color, delays []int, size, loopCount int) *gif.GIF {
	palette := color.Palette(colors)
	src := &gif.GIF{
		Config:    image.Config{Width: size, Height: size},
		LoopCount: loopCount,
	}
	for i, fill := range colors {
		src.Image = append(src.Image, solidFrame(image.Rect(0, 0, size, size), palette, fill))
		src.Delay = append(src.Delay, delays[i])
		src.Disposal = append(src.Disposal, gif.DisposalNone)
	}
	return src
}

func rgbaAt(img image.Image, x, y int) color.RGBA {
	return color.RGBAModel.Convert(img.At(x, y)).(color.RGBA)
}

func stripFrameColor(strip *image.RGBA, meta StripMetadata, k int) color.RGBA {
	col, row := k%meta.Cols, k/meta.Cols
	return rgbaAt(strip, col*meta.FrameWidth+meta.FrameWidth/2, row*meta.FrameHeight+meta.FrameHeight/2)
}

func decodeJPEG(t *testing.T, path string) image.Image {
	t.Helper()
	file, err := os.Open(path)
	if err != nil {
		t.Fatal(err)
	}
	defer func() { _ = file.Close() }()
	img, err := jpeg.Decode(file)
	if err != nil {
		t.Fatal(err)
	}
	return img
}

// nearColor reports whether two colors differ by at most tol per channel; JPEG is lossy.
func nearColor(got, want color.RGBA, tol int) bool {
	diff := func(a, b uint8) int {
		if a > b {
			return int(a) - int(b)
		}
		return int(b) - int(a)
	}
	return diff(got.R, want.R) <= tol && diff(got.G, want.G) <= tol && diff(got.B, want.B) <= tol
}

// ============================
// Tests
// ============================

func TestUniformScheduleDropsFramesAtClampedTick(t *testing.T) {
	delays := make([]int, 10)
	for i := range delays {
		delays[i] = 1
	}
	src := distinctGIF(distinctColors(10), delays, 8, 0)

	samples, tickMs, totalMs := uniformSchedule(src)

	if tickMs != 16 {
		t.Fatalf("tickMs = %d, want 16 (avg 10 clamped up)", tickMs)
	}
	if totalMs != 100 {
		t.Fatalf("totalMs = %d, want 100", totalMs)
	}
	want := []int{0, 1, 3, 4, 6, 8}
	if !reflect.DeepEqual(samples, want) {
		t.Fatalf("samples = %v, want %v", samples, want)
	}
}

func TestUniformScheduleDuplicatesFramesAtClampedTick(t *testing.T) {
	src := distinctGIF(distinctColors(3), []int{50, 50, 50}, 8, 0)

	samples, tickMs, totalMs := uniformSchedule(src)

	if tickMs != 100 {
		t.Fatalf("tickMs = %d, want 100 (avg 500 clamped down)", tickMs)
	}
	if totalMs != 1500 {
		t.Fatalf("totalMs = %d, want 1500", totalMs)
	}
	want := []int{0, 0, 0, 0, 0, 1, 1, 1, 1, 1, 2, 2, 2, 2, 2}
	if !reflect.DeepEqual(samples, want) {
		t.Fatalf("samples = %v, want %v", samples, want)
	}
}

func TestBuildStripSamplesColorsAndPoster(t *testing.T) {
	colors := distinctColors(10)
	delays := make([]int, 10)
	for i := range delays {
		delays[i] = 1
	}
	src := distinctGIF(colors, delays, 8, 0)

	strip, poster, meta, err := buildStrip(src, 8)
	if err != nil {
		t.Fatalf("buildStrip: %v", err)
	}
	if meta.FrameDurationMs != 16 || meta.FrameCount != 6 || meta.TotalDurationMs != 96 {
		t.Fatalf("meta = %+v, want tick 16 count 6 total 96", meta)
	}
	if strip.Bounds().Dx() != meta.Cols*meta.FrameWidth || strip.Bounds().Dy() != meta.Rows*meta.FrameHeight {
		t.Fatalf("strip size = %v, want %dx%d", strip.Bounds(), meta.Cols*meta.FrameWidth, meta.Rows*meta.FrameHeight)
	}
	wantSamples := []int{0, 1, 3, 4, 6, 8}
	for k, sourceIndex := range wantSamples {
		if got := stripFrameColor(strip, meta, k); got != colors[sourceIndex] {
			t.Fatalf("sample %d color = %v, want source frame %d color %v", k, got, sourceIndex, colors[sourceIndex])
		}
	}
	if got := rgbaAt(poster, 4, 4); got != colors[0] {
		t.Fatalf("poster color = %v, want first frame %v", got, colors[0])
	}
}

func TestBuildStripPadsLastRowTransparent(t *testing.T) {
	colors := distinctColors(10)
	delays := make([]int, 10)
	for i := range delays {
		delays[i] = 10
	}
	src := distinctGIF(colors, delays, 16, 0)

	strip, _, meta, err := buildStrip(src, 16)
	if err != nil {
		t.Fatalf("buildStrip: %v", err)
	}
	if meta.FrameCount != 10 || meta.Cols != 4 || meta.Rows != 3 {
		t.Fatalf("meta = %+v, want count 10 cols 4 rows 3", meta)
	}
	if got := stripFrameColor(strip, meta, 9); got != colors[9] {
		t.Fatalf("sample 9 color = %v, want %v", got, colors[9])
	}
	padding := stripFrameColor(strip, meta, 11)
	if padding.A != 0 {
		t.Fatalf("padding cell color = %v, want transparent", padding)
	}
}

func TestStripLayout(t *testing.T) {
	cases := []struct {
		count, frameW, frameH int
		wantCols, wantRows    int
	}{
		{1, 170, 170, 1, 1},
		{10, 170, 170, 4, 3},
		{240, 340, 191, 12, 20},
		{240, 191, 340, 20, 12},
		{240, 170, 170, 16, 15},
	}
	for _, tc := range cases {
		cols, rows := stripLayout(tc.count, tc.frameW, tc.frameH)
		if cols != tc.wantCols || rows != tc.wantRows {
			t.Errorf("stripLayout(%d, %d, %d) = %dx%d, want %dx%d", tc.count, tc.frameW, tc.frameH, cols, rows, tc.wantCols, tc.wantRows)
			continue
		}
		if cols*tc.frameW > maxStripDim || rows*tc.frameH > maxStripDim {
			t.Errorf("stripLayout(%d, %d, %d) dims %dx%d exceed %d", tc.count, tc.frameW, tc.frameH, cols*tc.frameW, rows*tc.frameH, maxStripDim)
		}
	}
}

func TestStripMetadataRoundTrip(t *testing.T) {
	want := StripMetadata{
		FrameWidth:      170,
		FrameHeight:     96,
		Cols:            4,
		Rows:            3,
		FrameCount:      10,
		FrameDurationMs: 100,
		TotalDurationMs: 1000,
		LoopCount:       -1,
	}
	data, err := json.Marshal(want)
	if err != nil {
		t.Fatal(err)
	}
	for _, key := range []string{`"frameWidth"`, `"frameHeight"`, `"cols"`, `"rows"`, `"frameCount"`, `"frameDurationMs"`, `"totalDurationMs"`, `"loopCount":-1`} {
		if !strings.Contains(string(data), key) {
			t.Fatalf("metadata JSON %s missing %s", data, key)
		}
	}
	var got StripMetadata
	if err := json.Unmarshal(data, &got); err != nil {
		t.Fatal(err)
	}
	if got != want {
		t.Fatalf("round trip = %+v, want %+v", got, want)
	}
}

func TestStripPathsNaming(t *testing.T) {
	stripPath, posterPath, metaPath := StripPaths("/cache/wp-5-170-v5")
	if stripPath != "/cache/wp-5-170-v5-strip.jpg" || posterPath != "/cache/wp-5-170-v5-poster.jpg" || metaPath != "/cache/wp-5-170-v5-strip.json" {
		t.Fatalf("paths = %q %q %q", stripPath, posterPath, metaPath)
	}
}

func TestGenerateWritesStripArtifacts(t *testing.T) {
	dir := t.TempDir()
	colors := distinctColors(10)
	delays := make([]int, 10)
	for i := range delays {
		delays[i] = 10
	}
	srcPath := filepath.Join(dir, "preview.gif")
	writeGIF(t, srcPath, distinctGIF(colors, delays, 32, 3))

	job := Job{ID: "wp", SrcPath: srcPath, DstPath: filepath.Join(dir, "cache", "wp-5-32-v5"), OutSize: 32}
	if err := Generate(job); err != nil {
		t.Fatalf("Generate: %v", err)
	}

	stripPath, posterPath, metaPath := StripPaths(job.DstPath)
	strip := decodeJPEG(t, stripPath)
	if strip.Bounds().Dx() != 128 || strip.Bounds().Dy() != 96 {
		t.Fatalf("strip size = %v, want 128x96", strip.Bounds())
	}
	if got := rgbaAt(strip, 1*32+16, 2*32+16); !nearColor(got, colors[9].(color.RGBA), 12) {
		t.Fatalf("strip frame 9 color = %v, want about %v", got, colors[9])
	}
	poster := decodeJPEG(t, posterPath)
	if poster.Bounds().Dx() != 32 || poster.Bounds().Dy() != 32 {
		t.Fatalf("poster size = %v, want 32x32", poster.Bounds())
	}
	if got := rgbaAt(poster, 16, 16); !nearColor(got, colors[0].(color.RGBA), 12) {
		t.Fatalf("poster color = %v, want about %v", got, colors[0])
	}
	meta, err := ReadStripMetadata(metaPath)
	if err != nil {
		t.Fatal(err)
	}
	want := StripMetadata{FrameWidth: 32, FrameHeight: 32, Cols: 4, Rows: 3, FrameCount: 10, FrameDurationMs: 100, TotalDurationMs: 1000, LoopCount: 3}
	if meta != want {
		t.Fatalf("meta = %+v, want %+v", meta, want)
	}
}

func TestGenerateStripFailureReturnsError(t *testing.T) {
	dir := t.TempDir()
	srcPath := filepath.Join(dir, "preview.gif")
	writeGIF(t, srcPath, solidGIF(t, 16, 1, 10))

	job := Job{ID: "wp", SrcPath: srcPath, DstPath: filepath.Join(dir, "wp-5-16-v5"), OutSize: 16}
	stripPath, _, _ := StripPaths(job.DstPath)
	if err := os.MkdirAll(stripPath, 0o755); err != nil {
		t.Fatal(err)
	}

	if err := Generate(job); err == nil {
		t.Fatal("Generate returned nil although the strip path is a directory")
	}
}
