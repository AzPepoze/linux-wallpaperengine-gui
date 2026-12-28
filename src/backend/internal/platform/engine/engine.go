package engine

import (
	"context"
	"os"
	"os/exec"
	"path/filepath"
	"regexp"
	"strings"
	"sync"
	"time"

	"linux-wallpaperengine-gui/src/backend/internal/logger"
)

const (
	defaultExecutable      = "linux-wallpaperengine"
	implementationAzpepoze = "azpepoze"
	implementationAlmamu   = "almamu"
)

// probeTimeout bounds the --version probe so a stalled engine can't block wallpaper setup.
var probeTimeout = 1500 * time.Millisecond

const probeContextGrace = 500 * time.Millisecond

// versionLinePattern matches azpepoze builds; 0.2.0 and older do not print the "(azpepoze)" part.
var versionLinePattern = regexp.MustCompile(`^linux-wallpaperengine [0-9]\S*( \(azpepoze\))?$`)

// ResolveExecutable returns the custom executable, or the default via PATH.
func ResolveExecutable(custom string) string {
	if strings.TrimSpace(custom) != "" {
		return custom
	}
	return defaultExecutable
}

// Identity names the engine build in use and where its executable lives.
type Identity struct {
	Implementation string
	Path           string
}

// Identify resolves the custom or default executable on PATH. It returns an empty Identity when no executable is found.
func Identify(customPath string) Identity {
	executable := ResolveExecutable(customPath)
	resolved, err := exec.LookPath(executable)
	if err != nil {
		return Identity{}
	}
	absolute, err := filepath.Abs(resolved)
	if err != nil {
		return Identity{}
	}

	if Detect(executable) {
		return Identity{Implementation: implementationAzpepoze, Path: absolute}
	}
	return Identity{Implementation: implementationAlmamu, Path: absolute}
}

// probeKey identifies one version of the executable file, so a replaced or newly installed engine is probed again.
type probeKey struct {
	path     string
	size     int64
	modified int64
}

var (
	detectMutex sync.Mutex
	detectCache = make(map[probeKey]bool)
)

// Detect probes the executable with `--version`. Results are cached per file version;
// a timeout is not cached, other failures count as upstream.
func Detect(execPath string) bool {
	detectMutex.Lock()
	defer detectMutex.Unlock()

	key, err := keyForExecutable(execPath)
	if err != nil {
		return false
	}
	if cached, exists := detectCache[key]; exists {
		return cached
	}

	isAzpepoze, timedOut := probe(execPath)
	if timedOut {
		logger.Printf("linux-wallpaperengine --version timed out; will probe again next time")
		return false
	}
	detectCache[key] = isAzpepoze

	if isAzpepoze {
		logger.Printf("detected azpepoze linux-wallpaperengine")
	} else {
		logger.Printf("detected upstream linux-wallpaperengine")
	}

	return isAzpepoze
}

// keyForExecutable returns the cache key of the real file behind execPath.
func keyForExecutable(execPath string) (probeKey, error) {
	resolved, err := exec.LookPath(execPath)
	if err != nil {
		return probeKey{}, err
	}
	realPath, err := filepath.EvalSymlinks(resolved)
	if err != nil {
		return probeKey{}, err
	}
	info, err := os.Stat(realPath)
	if err != nil {
		return probeKey{}, err
	}
	return probeKey{path: realPath, size: info.Size(), modified: info.ModTime().UnixNano()}, nil
}

// probe runs `--version`; it reports whether the output has an azpepoze version line, and whether it timed out.
func probe(execPath string) (isAzpepoze bool, timedOut bool) {
	output, timedOut, err := runEngine(execPath, probeTimeout, "--version")
	if err != nil {
		return false, timedOut
	}
	return hasVersionLine(string(output)), false
}

// runEngine runs the executable with args under timeout and returns its stdout; timedOut reports that the limit stopped it.
func runEngine(execPath string, timeout time.Duration, args ...string) (output []byte, timedOut bool, err error) {
	ctx, cancel := context.WithTimeout(context.Background(), timeout)
	defer cancel()

	command := exec.CommandContext(ctx, execPath, args...)
	// WaitDelay lets Wait return even if a grandchild holds the pipe open.
	command.WaitDelay = probeContextGrace

	output, err = command.Output()
	if err != nil {
		return nil, ctx.Err() == context.DeadlineExceeded, err
	}
	return output, false, nil
}

// hasVersionLine reports whether any output line is an engine version line.
func hasVersionLine(output string) bool {
	for _, raw := range strings.Split(output, "\n") {
		if versionLinePattern.MatchString(strings.TrimSpace(raw)) {
			return true
		}
	}
	return false
}
