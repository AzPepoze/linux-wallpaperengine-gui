package thumbnail

import (
	"image"
	"image/color"
	"image/draw"
	"image/gif"
	"os"
	"path/filepath"
	"testing"
)

// ============================
// Helpers
// ============================

var (
	testBlue  = color.RGBA{0, 0, 255, 255}
	testRed   = color.RGBA{255, 0, 0, 255}
	testGreen = color.RGBA{0, 255, 0, 255}
)

func solidFrame(bounds image.Rectangle, palette color.Palette, fill color.Color) *image.Paletted {
	frame := image.NewPaletted(bounds, palette)
	for y := bounds.Min.Y; y < bounds.Max.Y; y++ {
		for x := bounds.Min.X; x < bounds.Max.X; x++ {
			frame.Set(x, y, fill)
		}
	}
	return frame
}

func solidGIF(t *testing.T, size int, frameCount int, delay int) *gif.GIF {
	t.Helper()
	palette := color.Palette{testBlue, testRed, testGreen}
	src := &gif.GIF{Config: image.Config{Width: size, Height: size}}
	for i := 0; i < frameCount; i++ {
		src.Image = append(src.Image, solidFrame(image.Rect(0, 0, size, size), palette, testBlue))
		src.Delay = append(src.Delay, delay)
		src.Disposal = append(src.Disposal, gif.DisposalNone)
	}
	return src
}

func sumDelays(delays []int) int {
	total := 0
	for _, delay := range delays {
		total += delay
	}
	return total
}

func colorAt(frame *image.Paletted, x, y int) color.Color {
	return frame.Palette[frame.ColorIndexAt(x, y)]
}

// ============================
// Tests
// ============================

func TestRenderCapsFrameRateAndKeepsDuration(t *testing.T) {
	src := solidGIF(t, 300, 3, 2)

	out, err := Render(src, 170)
	if err != nil {
		t.Fatalf("Render: %v", err)
	}

	if out.Config.Width != 170 || out.Config.Height != 170 {
		t.Fatalf("size = %dx%d, want 170x170", out.Config.Width, out.Config.Height)
	}
	if len(out.Image) == 0 || len(out.Image) > 3 {
		t.Fatalf("frames = %d, want 1 to 3", len(out.Image))
	}
	if len(out.Delay) != len(out.Image) {
		t.Fatalf("delays = %d, frames = %d", len(out.Delay), len(out.Image))
	}
	want := sumDelays(src.Delay)
	if got := sumDelays(out.Delay); got < want-len(out.Image) || got > want+len(out.Image) {
		t.Fatalf("total delay = %d, want %d (+-1 per frame)", got, want)
	}
	for i, frame := range out.Image {
		if frame.Bounds() != image.Rect(0, 0, 170, 170) {
			t.Fatalf("frame %d bounds = %v", i, frame.Bounds())
		}
	}
}

func TestKeepScheduleKeepsSlowFrames(t *testing.T) {
	delays := []int{10, 10, 10, 10}
	slots := keepSchedule(delays)

	if len(slots) != len(delays) {
		t.Fatalf("kept %d frames, want %d", len(slots), len(delays))
	}
	for _, slot := range slots {
		if slot.delay != 10 {
			t.Fatalf("slot delay = %d, want 10", slot.delay)
		}
	}
}

func TestKeepScheduleFoldsSkippedDelayIntoKeptFrame(t *testing.T) {
	delays := []int{1, 1, 1, 1, 1, 1, 1, 1, 1, 1}
	slots := keepSchedule(delays)

	if sumDelays(slotDelays(slots)) != sumDelays(delays) {
		t.Fatalf("total delay changed: %v", slotDelays(slots))
	}
	if len(slots) != 6 {
		t.Fatalf("kept %d frames for 10 hundredths at 100fps, want 6 at the 60fps cap", len(slots))
	}
}

func TestRenderKeepsAllDelayThreeFrames(t *testing.T) {
	src := solidGIF(t, 32, 10, 3)

	out, err := Render(src, 32)
	if err != nil {
		t.Fatalf("Render: %v", err)
	}
	if len(out.Image) != 10 {
		t.Fatalf("frames = %d, want 10", len(out.Image))
	}
	for i, delay := range out.Delay {
		if delay != 3 {
			t.Fatalf("delay %d = %d, want 3", i, delay)
		}
	}
	if got := sumDelays(out.Delay); got != 30 {
		t.Fatalf("total delay = %d, want 30", got)
	}
}

func TestRenderDelayOneCapsAtSixtyFPS(t *testing.T) {
	src := solidGIF(t, 8, 120, 1)

	out, err := Render(src, 8)
	if err != nil {
		t.Fatalf("Render: %v", err)
	}
	if len(out.Image) != 72 {
		t.Fatalf("frames = %d, want 72 from 120 frames at 100fps capped to 60fps", len(out.Image))
	}
	if len(out.Delay) != len(out.Image) {
		t.Fatalf("delays = %d, frames = %d", len(out.Delay), len(out.Image))
	}
	if got := sumDelays(out.Delay); got != 120 {
		t.Fatalf("total delay = %d, want 120", got)
	}
}

func TestRenderDelayZeroTreatedAsDelayTwo(t *testing.T) {
	src := solidGIF(t, 16, 10, 0)

	out, err := Render(src, 16)
	if err != nil {
		t.Fatalf("Render: %v", err)
	}
	if len(out.Image) != 10 {
		t.Fatalf("frames = %d, want 10", len(out.Image))
	}
	for i, delay := range out.Delay {
		if delay != 2 {
			t.Fatalf("delay %d = %d, want 2", i, delay)
		}
	}
	if got := sumDelays(out.Delay); got != 2*len(src.Image) {
		t.Fatalf("total delay = %d, want %d", got, 2*len(src.Image))
	}
}

func slotDelays(slots []frameSlot) []int {
	delays := make([]int, len(slots))
	for i, slot := range slots {
		delays[i] = slot.delay
	}
	return delays
}

func TestRenderNeverUpscales(t *testing.T) {
	src := solidGIF(t, 100, 1, 10)

	out, err := Render(src, 340)
	if err != nil {
		t.Fatalf("Render: %v", err)
	}
	if out.Config.Width != 100 || out.Config.Height != 100 {
		t.Fatalf("size = %dx%d, want 100x100", out.Config.Width, out.Config.Height)
	}
	if OutputSize(100, 100, 340) != 100 {
		t.Fatalf("OutputSize(100, 100, 340) != 100")
	}
}

func TestRenderHonorsDisposalPrevious(t *testing.T) {
	palette := color.Palette{testBlue, testRed, testGreen}
	bounds := image.Rect(0, 0, 4, 4)
	src := &gif.GIF{
		Config: image.Config{Width: 4, Height: 4},
		Image: []*image.Paletted{
			solidFrame(bounds, palette, testBlue),
			solidFrame(image.Rect(0, 0, 2, 2), palette, testRed),
			solidFrame(image.Rect(3, 3, 4, 4), palette, testGreen),
		},
		Delay:    []int{50, 50, 50},
		Disposal: []byte{gif.DisposalNone, gif.DisposalPrevious, gif.DisposalNone},
	}

	out, err := Render(src, 4)
	if err != nil {
		t.Fatalf("Render: %v", err)
	}
	if len(out.Image) != 3 {
		t.Fatalf("frames = %d, want 3", len(out.Image))
	}
	if got := colorAt(out.Image[1], 0, 0); got != testRed {
		t.Fatalf("frame 1 at (0,0) = %v, want red", got)
	}
	if got := colorAt(out.Image[2], 0, 0); got != testBlue {
		t.Fatalf("frame 2 at (0,0) = %v, want blue after DisposalPrevious", got)
	}
	if got := colorAt(out.Image[2], 3, 3); got != testGreen {
		t.Fatalf("frame 2 at (3,3) = %v, want green", got)
	}
}

func TestRenderOutputFramesArePaletted(t *testing.T) {
	src := solidGIF(t, 64, 2, 10)

	out, err := Render(src, 32)
	if err != nil {
		t.Fatalf("Render: %v", err)
	}
	for i, frame := range out.Image {
		if len(frame.Palette) == 0 {
			t.Fatalf("frame %d has no palette", i)
		}
	}
}

func TestGenerateWritesCacheAndRemovesStale(t *testing.T) {
	dir := t.TempDir()
	srcPath := filepath.Join(dir, "preview.gif")
	writeGIF(t, srcPath, solidGIF(t, 300, 2, 10))

	cacheDir := filepath.Join(dir, "cache")
	if err := os.MkdirAll(cacheDir, 0o755); err != nil {
		t.Fatal(err)
	}
	stale := filepath.Join(cacheDir, "wp-1-170.gif")
	staleV1 := filepath.Join(cacheDir, "wp-1-170-v1.gif")
	staleStrip := filepath.Join(cacheDir, "wp-1-170-v1-strip.png")
	other := filepath.Join(cacheDir, "wp-other-1-2-170-v4.gif")
	for _, path := range []string{stale, staleV1, staleStrip, other} {
		if err := os.WriteFile(path, []byte("old"), 0o644); err != nil {
			t.Fatal(err)
		}
	}
	job := Job{ID: "wp", SrcPath: srcPath, DstPath: filepath.Join(cacheDir, "wp-5-170-v4.gif"), OutSize: 170}

	if err := Generate(job); err != nil {
		t.Fatalf("Generate: %v", err)
	}

	file, err := os.Open(job.DstPath)
	if err != nil {
		t.Fatalf("output missing: %v", err)
	}
	defer func() { _ = file.Close() }()
	decoded, err := gif.DecodeAll(file)
	if err != nil {
		t.Fatalf("output is not a gif: %v", err)
	}
	if decoded.Config.Width != 170 || decoded.Config.Height != 170 {
		t.Fatalf("output size = %dx%d, want 170x170", decoded.Config.Width, decoded.Config.Height)
	}
	for _, path := range []string{stale, staleV1, staleStrip} {
		if _, err := os.Stat(path); !os.IsNotExist(err) {
			t.Fatalf("stale thumbnail %s still exists: %v", path, err)
		}
	}
	if _, err := os.Stat(other); err != nil {
		t.Fatalf("thumbnail of another wallpaper was removed: %v", err)
	}
}

func TestRenderFramesMatchCompositeWithLocalPalette(t *testing.T) {
	const size = 64
	green := color.RGBA{0, 200, 0, 255}
	redPalette := color.Palette{testRed, color.RGBA{120, 0, 0, 255}}
	full := solidFrame(image.Rect(0, 0, size, size), color.Palette{green}, green)
	dot := image.NewPaletted(image.Rect(10, 10, 11, 11), redPalette)
	dot.SetColorIndex(10, 10, 0)
	src := &gif.GIF{
		Config:   image.Config{Width: size, Height: size},
		Image:    []*image.Paletted{full, dot},
		Delay:    []int{10, 10},
		Disposal: []byte{gif.DisposalNone, gif.DisposalNone},
	}

	out, err := Render(src, size)
	if err != nil {
		t.Fatalf("Render: %v", err)
	}
	if len(out.Image) != 2 {
		t.Fatalf("frames = %d, want 2", len(out.Image))
	}
	canvas := image.NewRGBA(image.Rect(0, 0, size, size))
	for index, frame := range src.Image {
		draw.Draw(canvas, frame.Bounds(), frame, frame.Bounds().Min, draw.Over)
		if got := meanAbsError(paletteToRGBA(out.Image[index]), canvas); got >= 6 {
			t.Fatalf("frame %d mean error = %.2f, want < 6", index, got)
		}
	}
}

func paletteToRGBA(frame *image.Paletted) *image.RGBA {
	rgba := image.NewRGBA(frame.Bounds())
	draw.Draw(rgba, rgba.Bounds(), frame, frame.Bounds().Min, draw.Src)
	return rgba
}

func meanAbsError(a, b *image.RGBA) float64 {
	var sum float64
	pixels := 0
	for y := a.Bounds().Min.Y; y < a.Bounds().Max.Y; y++ {
		for x := a.Bounds().Min.X; x < a.Bounds().Max.X; x++ {
			ar, ag, ab, _ := a.At(x, y).RGBA()
			br, bg, bb, _ := b.At(x, y).RGBA()
			sum += float64(absDiff(ar, br)+absDiff(ag, bg)+absDiff(ab, bb)) / 257
			pixels++
		}
	}
	return sum / float64(3*pixels)
}

func absDiff(a, b uint32) uint32 {
	if a > b {
		return a - b
	}
	return b - a
}

func TestGenerateBrokenGIFReturnsError(t *testing.T) {
	dir := t.TempDir()
	srcPath := filepath.Join(dir, "broken.gif")
	if err := os.WriteFile(srcPath, []byte("not a gif"), 0o644); err != nil {
		t.Fatal(err)
	}
	job := Job{ID: "broken", SrcPath: srcPath, DstPath: filepath.Join(dir, "broken-1-170-v4.gif"), OutSize: 170}

	if err := Generate(job); err == nil {
		t.Fatal("Generate on broken gif returned nil error")
	}
}

func TestIsOwnedThumb(t *testing.T) {
	cases := map[string]bool{
		"wp-1-170.gif":        true,
		"wp-1-170-v1.gif":     true,
		"wp-1-170-v3.gif":     true,
		"wp-1-170-v4.gif":     true,
		"wp-1-2-170-v3.gif":   false,
		"wp-1-2-170.gif":      false,
		"wp-x-170-v3.gif":     false,
		"wp-1-170.png":        false,
		"other-1-170-v3.gif":  false,
		"wp-1-170-v3.gif.tmp": false,
	}
	for name, want := range cases {
		if got := isOwnedThumb(name, "wp"); got != want {
			t.Errorf("isOwnedThumb(%q) = %v, want %v", name, got, want)
		}
	}
}

func writeGIF(t *testing.T, path string, src *gif.GIF) {
	t.Helper()
	file, err := os.Create(path)
	if err != nil {
		t.Fatal(err)
	}
	defer func() { _ = file.Close() }()
	if err := gif.EncodeAll(file, src); err != nil {
		t.Fatal(err)
	}
}
