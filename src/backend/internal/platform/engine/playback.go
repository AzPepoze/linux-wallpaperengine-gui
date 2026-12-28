package engine

import (
	"errors"
	"fmt"
	"os/exec"
	"strings"
	"time"
)

// The engine takes up to 0.5 s per wallpaper, so one call can take that long.
const playbackTimeout = 5 * time.Second

const pauseOption = "--pause"

// Without --pause the engine would start a wallpaper, so it is never called.
var ErrPlaybackUnsupported = errors.New("engine has no --pause option")

func SupportsPlayback(execPath string) bool {
	_, found := Options(execPath).Find(pauseOption)
	return found
}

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

func stderrText(err error) string {
	var exitErr *exec.ExitError
	if errors.As(err, &exitErr) {
		return strings.TrimSpace(string(exitErr.Stderr))
	}
	return ""
}
