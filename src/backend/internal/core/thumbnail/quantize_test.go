package thumbnail

import (
	"image"
	"image/color"
	"math/rand/v2"
	"testing"
)

// ============================
// Helpers
// ============================

func uniqueColorImage(t *testing.T, count int) *image.RGBA {
	t.Helper()
	const width = 20
	rng := rand.New(rand.NewPCG(1, 2))
	seen := make(map[color.RGBA]bool)
	img := image.NewRGBA(image.Rect(0, 0, width, count/width))
	for n := 0; n < count; {
		c := color.RGBA{uint8(rng.UintN(256)), uint8(rng.UintN(256)), uint8(rng.UintN(256)), 255}
		if seen[c] {
			continue
		}
		seen[c] = true
		img.SetRGBA(n%width, n/width, c)
		n++
	}
	return img
}

func paletteError(img *image.RGBA, palette color.Palette) float64 {
	var sum float64
	bounds := img.Bounds()
	for y := bounds.Min.Y; y < bounds.Max.Y; y++ {
		for x := bounds.Min.X; x < bounds.Max.X; x++ {
			want := img.RGBAAt(x, y)
			got := palette.Convert(want).(color.RGBA)
			sum += float64(absInt(int(want.R)-int(got.R)) + absInt(int(want.G)-int(got.G)) + absInt(int(want.B)-int(got.B)))
		}
	}
	return sum / float64(3*bounds.Dx()*bounds.Dy())
}

func absInt(v int) int {
	if v < 0 {
		return -v
	}
	return v
}

// ============================
// Tests
// ============================

func TestBuildPaletteLimitsColorsAndKeepsError(t *testing.T) {
	img := uniqueColorImage(t, 300)

	palette := buildPalette(img, maxPaletteColors)
	if len(palette) == 0 || len(palette) > maxPaletteColors {
		t.Fatalf("palette len = %d, want 1 to %d", len(palette), maxPaletteColors)
	}
	if got := paletteError(img, palette); got >= 8 {
		t.Fatalf("mean error = %.2f, want < 8", got)
	}
}

func TestBuildPaletteReservesTransparentIndex(t *testing.T) {
	img := image.NewRGBA(image.Rect(0, 0, 4, 4))
	for x := 0; x < 4; x++ {
		img.SetRGBA(x, 3, testRed)
	}

	palette := buildPalette(img, 16)
	if palette[0] != (color.RGBA{}) {
		t.Fatalf("palette[0] = %v, want transparent", palette[0])
	}
	for i, c := range palette[1:] {
		if _, _, _, a := c.RGBA(); a == 0 {
			t.Fatalf("palette[%d] is transparent, want only index 0", i+1)
		}
	}
	if got := palette.Index(color.RGBA{}); got != 0 {
		t.Fatalf("transparent pixels map to index %d, want 0", got)
	}
}

func TestBuildPaletteFullyTransparentImage(t *testing.T) {
	img := image.NewRGBA(image.Rect(0, 0, 2, 2))

	palette := buildPalette(img, maxPaletteColors)
	if len(palette) != 1 || palette[0] != (color.RGBA{}) {
		t.Fatalf("palette = %v, want only the transparent color", palette)
	}
}
