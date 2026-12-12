package thumbnail

import (
	"image"
	"image/color"
	"image/gif"
	"image/jpeg"
	"os"
	"path/filepath"
	"strings"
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

func TestGenerateWritesJPEGStripAndNoGIF(t *testing.T) {
	dir := t.TempDir()
	srcPath := filepath.Join(dir, "preview.gif")
	writeGIF(t, srcPath, solidGIF(t, 300, 2, 10))
	cacheDir := filepath.Join(dir, "cache")
	job := Job{ID: "wp", SrcPath: srcPath, DstPath: filepath.Join(cacheDir, "wp-5-170-v5"), OutSize: 170}

	if err := Generate(job); err != nil {
		t.Fatalf("Generate: %v", err)
	}

	entries, err := os.ReadDir(cacheDir)
	if err != nil {
		t.Fatal(err)
	}
	for _, entry := range entries {
		if strings.HasSuffix(entry.Name(), ".gif") {
			t.Fatalf("cache holds a GIF thumbnail: %s", entry.Name())
		}
	}
	stripPath, posterPath, _ := StripPaths(job.DstPath)
	for _, path := range []string{stripPath, posterPath} {
		file, err := os.Open(path)
		if err != nil {
			t.Fatal(err)
		}
		if _, err := jpeg.Decode(file); err != nil {
			t.Fatalf("%s is not a JPEG: %v", filepath.Base(path), err)
		}
		_ = file.Close()
	}
}

func TestFlattenOnBlackCompositesTransparentPixels(t *testing.T) {
	img := image.NewRGBA(image.Rect(0, 0, 2, 1))
	img.SetRGBA(0, 0, color.RGBA{0, 0, 0, 0})
	img.SetRGBA(1, 0, color.RGBA{128, 0, 0, 128})

	flat := flattenOnBlack(img)
	if got := flat.RGBAAt(0, 0); got != (color.RGBA{0, 0, 0, 255}) {
		t.Fatalf("transparent pixel = %v, want opaque black", got)
	}
	if got := flat.RGBAAt(1, 0); got.A != 255 || got.R < 125 || got.R > 131 || got.G != 0 || got.B != 0 {
		t.Fatalf("half-transparent red pixel = %v, want about opaque (128,0,0)", got)
	}
}

func TestGenerateBrokenGIFReturnsError(t *testing.T) {
	dir := t.TempDir()
	srcPath := filepath.Join(dir, "broken.gif")
	if err := os.WriteFile(srcPath, []byte("not a gif"), 0o644); err != nil {
		t.Fatal(err)
	}
	job := Job{ID: "broken", SrcPath: srcPath, DstPath: filepath.Join(dir, "broken-1-170-v5"), OutSize: 170}

	if err := Generate(job); err == nil {
		t.Fatal("Generate on broken gif returned nil error")
	}
}

func TestGenerateRemovesStaleOwnedFilesOnly(t *testing.T) {
	dir := t.TempDir()
	srcPath := filepath.Join(dir, "preview.gif")
	writeGIF(t, srcPath, solidGIF(t, 300, 2, 10))

	cacheDir := filepath.Join(dir, "cache")
	if err := os.MkdirAll(cacheDir, 0o755); err != nil {
		t.Fatal(err)
	}
	staleStrip := filepath.Join(cacheDir, "wp-1-170-v4-strip.jpg")
	stalePoster := filepath.Join(cacheDir, "wp-1-170-v5-poster.jpg")
	staleMeta := filepath.Join(cacheDir, "wp-1-170-v5-strip.json")
	oldFormat := filepath.Join(cacheDir, "wp-1-170-v4.gif")
	other := filepath.Join(cacheDir, "wp-other-1-2-170-v5-strip.jpg")
	for _, path := range []string{staleStrip, stalePoster, staleMeta, oldFormat, other} {
		if err := os.WriteFile(path, []byte("old"), 0o644); err != nil {
			t.Fatal(err)
		}
	}
	job := Job{ID: "wp", SrcPath: srcPath, DstPath: filepath.Join(cacheDir, "wp-5-170-v5"), OutSize: 170}

	if err := Generate(job); err != nil {
		t.Fatalf("Generate: %v", err)
	}

	for _, path := range []string{staleStrip, stalePoster, staleMeta} {
		if _, err := os.Stat(path); !os.IsNotExist(err) {
			t.Fatalf("stale file %s still exists: %v", filepath.Base(path), err)
		}
	}
	for _, path := range []string{oldFormat, other} {
		if _, err := os.Stat(path); err != nil {
			t.Fatalf("%s was removed: %v", filepath.Base(path), err)
		}
	}
}

func TestIsOwnedThumb(t *testing.T) {
	cases := map[string]bool{
		"wp-1-170-v5-strip.jpg":     true,
		"wp-1-170-v5-poster.jpg":    true,
		"wp-1-170-v5-strip.json":    true,
		"wp-1-170-strip.jpg":        true,
		"wp-1-170-v4.gif":           false,
		"wp-1-170-v4-strip.png":     false,
		"wp-1-2-170-v5-strip.jpg":   false,
		"wp-x-170-v5-strip.jpg":     false,
		"other-1-170-v5-strip.jpg":  false,
		"wp-1-170-v5-strip.jpg.tmp": false,
	}
	for name, want := range cases {
		if got := ownedThumbPattern("wp").MatchString(name); got != want {
			t.Errorf("owned(%q) = %v, want %v", name, got, want)
		}
	}
}

func TestOwnedThumbBaseGroupsSuffixes(t *testing.T) {
	match := ownedThumbPattern("wp").FindStringSubmatch("wp-1-170-v5-poster.jpg")
	if match == nil || match[1] != "wp-1-170-v5" {
		t.Fatalf("base = %v, want wp-1-170-v5", match)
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
