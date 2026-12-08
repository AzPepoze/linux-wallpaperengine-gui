package thumbnail

import (
	"errors"
	"image"
	"image/color"
	"image/draw"
	"image/gif"
	"os"
	"path/filepath"

	xdraw "golang.org/x/image/draw"

	"linux-wallpaperengine-gui/src/backend/internal/logger"
)

// ============================
// Config
// ============================

const (
	maxFPS              = 12
	hundredthsPerSecond = 100
	minFrameDelay       = 2
	defaultFrameDelay   = 10
	tempPattern         = ".tmp-*.gif"
)

var errNoFrames = errors.New("gif has no frames")

// ============================
// Types
// ============================

type frameSlot struct {
	index int
	delay int
}

// ============================
// Helpers
// ============================

func frameDelay(delay int) int {
	if delay < minFrameDelay {
		return defaultFrameDelay
	}
	return delay
}

// keepSchedule picks the frames that fit the frame-rate cap and gives each one the time of the frames it replaces.
func keepSchedule(delays []int) []frameSlot {
	starts := make([]int, len(delays)+1)
	for i, delay := range delays {
		starts[i+1] = starts[i] + frameDelay(delay)
	}

	var kept []int
	for i := range delays {
		if starts[i]*maxFPS >= len(kept)*hundredthsPerSecond {
			kept = append(kept, i)
		}
	}

	slots := make([]frameSlot, len(kept))
	for k, index := range kept {
		end := starts[len(delays)]
		if k+1 < len(kept) {
			end = starts[kept[k+1]]
		}
		slots[k] = frameSlot{index: index, delay: end - starts[index]}
	}
	return slots
}

func disposalAt(src *gif.GIF, index int) byte {
	if index < len(src.Disposal) {
		return src.Disposal[index]
	}
	return gif.DisposalNone
}

func framePalette(src *gif.GIF, frame *image.Paletted) (color.Palette, error) {
	if len(frame.Palette) > 0 {
		return frame.Palette, nil
	}
	if palette, ok := src.Config.ColorModel.(color.Palette); ok && len(palette) > 0 {
		return palette, nil
	}
	return nil, errors.New("gif frame has no palette")
}

func scaledSize(width, height, outSize int) (int, int) {
	if width >= height {
		return outSize, max(1, (height*outSize+width/2)/width)
	}
	return max(1, (width*outSize+height/2)/height), outSize
}

func scaleCanvas(canvas *image.RGBA, outWidth, outHeight int) *image.RGBA {
	bounds := canvas.Bounds()
	if outWidth == bounds.Dx() && outHeight == bounds.Dy() {
		return cloneRGBA(canvas)
	}
	scaled := image.NewRGBA(image.Rect(0, 0, outWidth, outHeight))
	xdraw.ApproxBiLinear.Scale(scaled, scaled.Bounds(), canvas, bounds, draw.Src, nil)
	return scaled
}

func toPaletted(src *gif.GIF, frame *image.Paletted, canvas *image.RGBA, outWidth, outHeight int) (*image.Paletted, error) {
	palette, err := framePalette(src, frame)
	if err != nil {
		return nil, err
	}
	scaled := scaleCanvas(canvas, outWidth, outHeight)
	out := image.NewPaletted(scaled.Bounds(), palette)
	draw.FloydSteinberg.Draw(out, out.Bounds(), scaled, scaled.Bounds().Min)
	return out, nil
}

func cloneRGBA(src *image.RGBA) *image.RGBA {
	dst := image.NewRGBA(src.Bounds())
	copy(dst.Pix, src.Pix)
	return dst
}

func applyDisposal(canvas *image.RGBA, backup *image.RGBA, frame *image.Paletted, disposal byte) {
	switch disposal {
	case gif.DisposalBackground:
		draw.Draw(canvas, frame.Bounds(), image.Transparent, image.Point{}, draw.Src)
	case gif.DisposalPrevious:
		copy(canvas.Pix, backup.Pix)
	}
}

// ============================
// Main logic
// ============================

// Render composes the GIF frames, keeps those within the frame-rate cap and scales them to fit thumbSize.
func Render(src *gif.GIF, thumbSize int) (*gif.GIF, error) {
	if len(src.Image) == 0 {
		return nil, errNoFrames
	}

	width, height := src.Config.Width, src.Config.Height
	outSize := OutputSize(width, height, thumbSize)
	outWidth, outHeight := scaledSize(width, height, outSize)

	delays := src.Delay
	if len(delays) < len(src.Image) {
		delays = make([]int, len(src.Image))
	}
	schedule := keepSchedule(delays)

	canvas := image.NewRGBA(image.Rect(0, 0, width, height))
	out := &gif.GIF{
		Config:    image.Config{Width: outWidth, Height: outHeight},
		LoopCount: src.LoopCount,
	}

	next := 0
	for index, frame := range src.Image {
		var backup *image.RGBA
		if disposalAt(src, index) == gif.DisposalPrevious {
			backup = cloneRGBA(canvas)
		}

		draw.Draw(canvas, frame.Bounds(), frame, frame.Bounds().Min, draw.Over)

		if next < len(schedule) && schedule[next].index == index {
			paletted, err := toPaletted(src, frame, canvas, outWidth, outHeight)
			if err != nil {
				return nil, err
			}
			out.Image = append(out.Image, paletted)
			out.Delay = append(out.Delay, schedule[next].delay)
			out.Disposal = append(out.Disposal, gif.DisposalNone)
			next++
		}

		applyDisposal(canvas, backup, frame, disposalAt(src, index))
	}
	return out, nil
}

// Generate decodes job.SrcPath, renders it and writes job.DstPath atomically.
func Generate(job Job) error {
	file, err := os.Open(job.SrcPath)
	if err != nil {
		return err
	}
	src, err := gif.DecodeAll(file)
	closeErr := file.Close()
	if err != nil {
		return err
	}
	if closeErr != nil {
		return closeErr
	}

	rendered, err := Render(src, job.OutSize)
	if err != nil {
		return err
	}
	return writeAtomic(job, rendered)
}

func writeAtomic(job Job, rendered *gif.GIF) error {
	dir := filepath.Dir(job.DstPath)
	if err := os.MkdirAll(dir, 0o755); err != nil {
		return err
	}
	temp, err := os.CreateTemp(dir, tempPattern)
	if err != nil {
		return err
	}
	defer os.Remove(temp.Name())

	if err := gif.EncodeAll(temp, rendered); err != nil {
		temp.Close()
		return err
	}
	if err := temp.Close(); err != nil {
		return err
	}
	if err := os.Rename(temp.Name(), job.DstPath); err != nil {
		return err
	}
	if err := removeStaleThumbs(job); err != nil {
		logger.Printf("Failed to remove old thumbnails for %s: %v", job.ID, err)
	}
	return nil
}
