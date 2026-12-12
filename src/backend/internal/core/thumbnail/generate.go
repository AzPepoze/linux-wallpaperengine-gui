package thumbnail

import (
	"errors"
	"image"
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

const defaultFrameDelay = 2

var errNoFrames = errors.New("gif has no frames")

// ============================
// Helpers
// ============================

func frameDelay(delay int) int {
	if delay <= 0 {
		return defaultFrameDelay
	}
	return delay
}

func disposalAt(src *gif.GIF, index int) byte {
	if index < len(src.Disposal) {
		return src.Disposal[index]
	}
	return gif.DisposalNone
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

// walkComposed calls visit with the composed canvas for each source frame, applying disposal after each visit.
func walkComposed(src *gif.GIF, visit func(index int, canvas *image.RGBA)) {
	canvas := image.NewRGBA(image.Rect(0, 0, src.Config.Width, src.Config.Height))
	for index, frame := range src.Image {
		var backup *image.RGBA
		if disposalAt(src, index) == gif.DisposalPrevious {
			backup = cloneRGBA(canvas)
		}
		draw.Draw(canvas, frame.Bounds(), frame, frame.Bounds().Min, draw.Over)
		visit(index, canvas)
		applyDisposal(canvas, backup, frame, disposalAt(src, index))
	}
}

// ============================
// Main logic
// ============================

// Generate decodes job.SrcPath and writes its strip, poster and metadata files atomically.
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

	if err := writeStripArtifacts(job, src); err != nil {
		return err
	}
	if err := removeStaleThumbs(job); err != nil {
		logger.Printf("Failed to remove old thumbnails for %s: %v", job.ID, err)
	}
	return nil
}

func writeFileAtomic(dstPath, pattern string, write func(temp *os.File) error) error {
	dir := filepath.Dir(dstPath)
	if err := os.MkdirAll(dir, 0o755); err != nil {
		return err
	}
	temp, err := os.CreateTemp(dir, pattern)
	if err != nil {
		return err
	}
	defer func() { _ = os.Remove(temp.Name()) }()

	if err := write(temp); err != nil {
		_ = temp.Close()
		return err
	}
	if err := temp.Close(); err != nil {
		return err
	}
	return os.Rename(temp.Name(), dstPath)
}
