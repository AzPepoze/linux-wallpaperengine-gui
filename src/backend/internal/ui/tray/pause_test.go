package tray

import (
	"fmt"
	"os"
	"path/filepath"
	"strings"
	"sync"
	"testing"
	"time"

	"linux-wallpaperengine-gui/src/backend/internal/platform/process"
)

// ============================
// Types
// ============================

type fakeEntry struct {
	mutex sync.Mutex
	title string
	shown bool
}

func (entry *fakeEntry) SetTitle(title string) {
	entry.mutex.Lock()
	defer entry.mutex.Unlock()
	entry.title = title
}

func (entry *fakeEntry) Show() {
	entry.mutex.Lock()
	defer entry.mutex.Unlock()
	entry.shown = true
}

func (entry *fakeEntry) Hide() {
	entry.mutex.Lock()
	defer entry.mutex.Unlock()
	entry.shown = false
}

func (entry *fakeEntry) snapshot() (string, bool) {
	entry.mutex.Lock()
	defer entry.mutex.Unlock()
	return entry.title, entry.shown
}

// ============================
// Helpers
// ============================

// fakeEngine writes a shell engine. With withPause it advertises --pause; --pause exits with pauseExit.
// Every call is appended to the returned log file, one line per call.
func fakeEngine(t *testing.T, withPause bool, pauseExit int) (string, string) {
	t.Helper()
	dir := t.TempDir()
	logPath := filepath.Join(dir, "calls.log")
	helpPath := filepath.Join(dir, "help.json")

	options := `{"names":["--fps"],"kind":"int","default":"30","description":"fps","setting":false,"live":false}`
	if withPause {
		options = `{"names":["--pause"],"kind":"flag","default":"","description":"pause","setting":false,"live":false}`
	}
	help := fmt.Sprintf(`{"schema":1,"version":"0.4.0","groups":[{"id":"g","title":"t","options":[%s]}]}`, options)
	if err := os.WriteFile(helpPath, []byte(help), 0644); err != nil {
		t.Fatalf("failed to write help json: %v", err)
	}

	body := fmt.Sprintf(`case "$1" in
--version) echo "linux-wallpaperengine 0.4.0 (azpepoze)"; exit 0 ;;
--help-json) cat %[1]q; exit 0 ;;
--pause) echo "--pause" >> %[2]q; sleep 0.3; if [ %[3]d -ne 0 ]; then echo "no wallpaper running" >&2; fi; exit %[3]d ;;
--resume) echo "--resume" >> %[2]q; exit 0 ;;
*) echo "wallpaper $*" >> %[2]q; exec sleep 30 ;;
esac`, helpPath, logPath, pauseExit)

	scriptPath := filepath.Join(dir, "fake-engine")
	if err := os.WriteFile(scriptPath, []byte("#!/bin/sh\n"+body+"\n"), 0755); err != nil {
		t.Fatalf("failed to write fake engine: %v", err)
	}
	return scriptPath, logPath
}

func readCalls(t *testing.T, logPath string) []string {
	t.Helper()
	data, err := os.ReadFile(logPath)
	if err != nil && !os.IsNotExist(err) {
		t.Fatalf("failed to read call log: %v", err)
	}
	var calls []string
	for _, line := range strings.Split(string(data), "\n") {
		if line != "" {
			calls = append(calls, line)
		}
	}
	return calls
}

func countCalls(calls []string, name string) int {
	count := 0
	for _, call := range calls {
		if call == name {
			count++
		}
	}
	return count
}

func waitFor(t *testing.T, condition func() bool) {
	t.Helper()
	deadline := time.Now().Add(3 * time.Second)
	for time.Now().Before(deadline) {
		if condition() {
			return
		}
		time.Sleep(10 * time.Millisecond)
	}
	t.Fatalf("condition not met within 3s")
}

// setupItem builds a pause item over a real process manager and a fake engine.
func setupItem(t *testing.T, executable string) (*pauseItem, *fakeEntry, *process.Manager) {
	t.Helper()
	manager := process.NewManager()
	t.Cleanup(func() { manager.UpdateWallpapers(nil) })
	entry := &fakeEntry{}
	item := &pauseItem{
		entry:      entry,
		manager:    manager,
		executable: func() string { return executable },
	}
	manager.OnChange(item.refreshLabel)
	return item, entry, manager
}

func startWallpaper(manager *process.Manager, executable string, command string) {
	manager.UpdateWallpapers([]process.DesiredWallpaper{{Screen: "HDMI-1", Exec: executable, Args: []string{"dir"}, Command: command}})
}

func labelOf(entry *fakeEntry) string {
	title, _ := entry.snapshot()
	return title
}

// ============================
// Main logic
// ============================

func TestPauseItemShownWhenEngineHasPause(t *testing.T) {
	executable, _ := fakeEngine(t, true, 0)
	item, entry, _ := setupItem(t, executable)

	item.refreshVisibility()
	waitFor(t, func() bool {
		_, shown := entry.snapshot()
		return shown
	})
}

func TestPauseItemHiddenAndNeverCallsPauseWithoutOption(t *testing.T) {
	executable, logPath := fakeEngine(t, false, 0)
	item, entry, manager := setupItem(t, executable)
	startWallpaper(manager, executable, "wallpaper")

	item.refreshVisibility()
	waitFor(t, func() bool {
		_, shown := entry.snapshot()
		return !shown
	})
	item.toggle()

	if countCalls(readCalls(t, logPath), "--pause") != 0 {
		t.Fatalf("--pause must not run on an engine without the option")
	}
	if manager.AllPaused() {
		t.Fatalf("nothing may be paused when the option is missing")
	}
}

func TestPauseThenResumeSwitchesLabel(t *testing.T) {
	executable, logPath := fakeEngine(t, true, 0)
	item, entry, manager := setupItem(t, executable)
	startWallpaper(manager, executable, "wallpaper")
	item.refreshLabel()

	item.toggle()
	waitFor(t, func() bool { return labelOf(entry) == menuText("resumeWallpaper") })
	if !manager.AllPaused() {
		t.Fatalf("after pause: AllPaused must be true")
	}

	item.toggle()
	waitFor(t, func() bool { return labelOf(entry) == menuText("pauseWallpaper") })
	if manager.AllPaused() {
		t.Fatalf("after resume: AllPaused must be false")
	}

	calls := readCalls(t, logPath)
	if countCalls(calls, "--pause") != 1 || countCalls(calls, "--resume") != 1 {
		t.Fatalf("expected one --pause and one --resume, got %v", calls)
	}
}

func TestFailedPauseKeepsLabel(t *testing.T) {
	executable, _ := fakeEngine(t, true, 1)
	item, entry, manager := setupItem(t, executable)
	startWallpaper(manager, executable, "wallpaper")
	item.refreshLabel()

	item.toggle()
	if manager.AllPaused() {
		t.Fatalf("a refused pause must not mark wallpapers paused")
	}
	if labelOf(entry) != menuText("pauseWallpaper") {
		t.Fatalf("label after failed pause = %q", labelOf(entry))
	}
}

func TestRestartAfterPauseShowsPauseAgain(t *testing.T) {
	executable, _ := fakeEngine(t, true, 0)
	item, entry, manager := setupItem(t, executable)
	startWallpaper(manager, executable, "wallpaper")
	item.toggle()

	startWallpaper(manager, executable, "wallpaper-restarted")

	waitFor(t, func() bool { return labelOf(entry) == menuText("pauseWallpaper") })
	if manager.AllPaused() {
		t.Fatalf("a restarted wallpaper must play")
	}
}

func TestTwoClicksAtOnceRunOneCommand(t *testing.T) {
	executable, logPath := fakeEngine(t, true, 0)
	item, _, manager := setupItem(t, executable)
	startWallpaper(manager, executable, "wallpaper")

	var group sync.WaitGroup
	for click := 0; click < 2; click++ {
		group.Add(1)
		go func() {
			defer group.Done()
			item.toggle()
		}()
	}
	group.Wait()

	if countCalls(readCalls(t, logPath), "--pause") != 1 {
		t.Fatalf("two clicks at once must run one --pause, got %v", readCalls(t, logPath))
	}
}
