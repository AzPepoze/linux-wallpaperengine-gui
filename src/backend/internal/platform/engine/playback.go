package engine

import (
	"errors"
	"fmt"
	"os/exec"
	"strings"
	"time"
)

// playbackTimeout bounds one --pause or --resume call; the engine takes up to 0.5 s per wallpaper.
const playbackTimeout = 5 * time.Second

const pauseOption = "--pause"

// ErrPlaybackUnsupported means the engine has no --pause option, so calling it would start a wallpaper.
var ErrPlaybackUnsupported = errors.New("engine has no --pause option")

// SupportsPlayback reports whether the engine has the --pause option.
func SupportsPlayback(execPath string) bool {
	_, found := Options(execPath).Find(pauseOption)
	return found
}

// SetPlayback runs `--pause` or `--resume` for every running wallpaper. A failed run returns an error that carries the engine's stderr.
func SetPlayback(execPath string, paused bool) error {
	if !SupportsPlayback(execPath) {
		return ErrPlaybackUnsupported
	}

	flag := "--resume"
	if paused {
		flag = pauseOption
	}
	_, _, err := runEngine(execPath, playbackTimeout, flag)
	if err == nil {
		return nil
	}
	return fmt.Errorf("%s failed: %w: %s", flag, err, stderrText(err))
}

// stderrText returns the stderr of a failed engine run, or an empty string when there is none.
func stderrText(err error) string {
	var exitErr *exec.ExitError
	if errors.As(err, &exitErr) {
		return strings.TrimSpace(string(exitErr.Stderr))
	}
	return ""
}
