package thumbnail

import (
	"cmp"
	"image"
	"image/color"
	"slices"
)

// ============================
// Config
// ============================

const maxPaletteColors = 256

// ============================
// Types
// ============================

type rgb [3]uint8

type weightedColor struct {
	value rgb
	count int
}

type colorBox struct {
	colors []weightedColor
	pixels int
}

// ============================
// Helpers
// ============================

func countColors(img *image.RGBA) (map[rgb]int, bool) {
	counts := make(map[rgb]int)
	hasTransparent := false
	for i := 0; i < len(img.Pix); i += 4 {
		if img.Pix[i+3] == 0 {
			hasTransparent = true
			continue
		}
		counts[rgb{img.Pix[i], img.Pix[i+1], img.Pix[i+2]}]++
	}
	return counts, hasTransparent
}

func newColorBox(counts map[rgb]int) colorBox {
	box := colorBox{colors: make([]weightedColor, 0, len(counts))}
	for value, count := range counts {
		box.colors = append(box.colors, weightedColor{value: value, count: count})
		box.pixels += count
	}
	slices.SortFunc(box.colors, func(a, b weightedColor) int {
		return cmp.Compare(packRGB(a.value), packRGB(b.value))
	})
	return box
}

func packRGB(value rgb) int {
	return int(value[0])<<16 | int(value[1])<<8 | int(value[2])
}

func widestChannel(colors []weightedColor) int {
	best, bestRange := 0, -1
	for channel := range 3 {
		low, high := uint8(255), uint8(0)
		for _, c := range colors {
			low = min(low, c.value[channel])
			high = max(high, c.value[channel])
		}
		if int(high-low) > bestRange {
			best, bestRange = channel, int(high-low)
		}
	}
	return best
}

func (box colorBox) split() (colorBox, colorBox, bool) {
	if len(box.colors) < 2 {
		return colorBox{}, colorBox{}, false
	}
	channel := widestChannel(box.colors)
	slices.SortStableFunc(box.colors, func(a, b weightedColor) int {
		return cmp.Compare(a.value[channel], b.value[channel])
	})

	half := box.pixels / 2
	cut, running := 1, box.colors[0].count
	for cut < len(box.colors)-1 && running < half {
		running += box.colors[cut].count
		cut++
	}
	left := colorBox{colors: box.colors[:cut], pixels: running}
	right := colorBox{colors: box.colors[cut:], pixels: box.pixels - running}
	return left, right, true
}

func (box colorBox) average() color.RGBA {
	var sums [3]int
	for _, c := range box.colors {
		for channel := range 3 {
			sums[channel] += int(c.value[channel]) * c.count
		}
	}
	return color.RGBA{
		R: uint8(sums[0] / box.pixels),
		G: uint8(sums[1] / box.pixels),
		B: uint8(sums[2] / box.pixels),
		A: 255,
	}
}

// ============================
// Main logic
// ============================

// buildPalette returns at most maxColors colors for img using median cut.
// Fully transparent pixels get index 0 (color.RGBA{}), which the GIF encoder uses as the transparent index.
func buildPalette(img *image.RGBA, maxColors int) color.Palette {
	counts, hasTransparent := countColors(img)
	palette := make(color.Palette, 0, maxColors)
	if hasTransparent {
		palette = append(palette, color.RGBA{})
	}

	if len(counts) == 0 {
		return palette
	}
	boxes := []colorBox{newColorBox(counts)}
	for len(boxes) < maxColors-len(palette) {
		index := splittableBox(boxes)
		if index < 0 {
			break
		}
		left, right, _ := boxes[index].split()
		boxes[index] = left
		boxes = append(boxes, right)
	}
	for _, box := range boxes {
		palette = append(palette, box.average())
	}
	return palette
}

// splittableBox returns the index of the box with the most pixels that still holds two or more colors, or -1.
func splittableBox(boxes []colorBox) int {
	best := -1
	for i, box := range boxes {
		if len(box.colors) < 2 {
			continue
		}
		if best < 0 || box.pixels > boxes[best].pixels {
			best = i
		}
	}
	return best
}
