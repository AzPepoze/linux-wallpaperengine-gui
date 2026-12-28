package process

import (
	"fmt"
	"os"
	"os/exec"
	"path/filepath"
	"strconv"
	"strings"
	"sync"
	"syscall"
	"testing"
	"time"
)

type activeSnapshot struct {
	cmd     *exec.Cmd
	command string
	exited  <-chan struct{}
}

func writeTestScript(t *testing.T, body string) string {
	t.Helper()

	path := filepath.Join(t.TempDir(), "fake-engine")
	if err := os.WriteFile(path, []byte("#!/bin/sh\n"+body+"\n"), 0755); err != nil {
		t.Fatalf("failed to write test script: %v", err)
	}
	return path
}

func desiredWallpaper(screen, execPath, fullCommand string) []DesiredWallpaper {
	return []DesiredWallpaper{
		{Screen: screen, Exec: execPath, Command: fullCommand},
	}
}

func readActive(manager *Manager, screen string) (activeSnapshot, bool) {
	manager.mutex.Lock()
	defer manager.mutex.Unlock()

	active, exists := manager.activeWallpapers[screen]
	if !exists {
		return activeSnapshot{}, false
	}
	return activeSnapshot{cmd: active.Cmd, command: active.Desired.Command, exited: active.exited}, true
}

func killProcessGroup(command *exec.Cmd) {
	if command == nil || command.Process == nil {
		return
	}
	if processGroupID, err := syscall.Getpgid(command.Process.Pid); err == nil {
		_ = syscall.Kill(-processGroupID, syscall.SIGKILL)
		return
	}
	_ = command.Process.Kill()
}

func cleanupManager(t *testing.T, manager *Manager) {
	t.Helper()
	t.Cleanup(func() {
		manager.mutex.Lock()
		defer manager.mutex.Unlock()
		for screen, active := range manager.activeWallpapers {
			killProcessGroup(active.Cmd)
			delete(manager.activeWallpapers, screen)
		}
	})
}

func cleanupCommand(t *testing.T, command *exec.Cmd) {
	t.Helper()
	t.Cleanup(func() { killProcessGroup(command) })
}

func waitFor(t *testing.T, timeout time.Duration, condition func() bool) {
	t.Helper()

	deadline := time.Now().Add(timeout)
	for time.Now().Before(deadline) {
		if condition() {
			return
		}
		time.Sleep(10 * time.Millisecond)
	}
	t.Fatalf("condition not met within %v", timeout)
}

// handoffScript exits at once when given "quick" and otherwise runs until killed.
func handoffScript(t *testing.T) string {
	return writeTestScript(t, "if [ \"$1\" = quick ]; then exit 0; fi\nexec sleep 30")
}

func TestHandoffKeepsOwnerWhenCandidateExits(t *testing.T) {
	manager := NewManager()
	manager.SetControlSocketHandoff(true)
	cleanupManager(t, manager)

	script := handoffScript(t)
	manager.spawnWallpaper(DesiredWallpaper{Screen: "HDMI-1", Exec: script, Command: "old-command"})

	owner, exists := readActive(manager, "HDMI-1")
	if !exists {
		t.Fatalf("expected owner to be tracked")
	}
	cleanupCommand(t, owner.cmd)

	manager.UpdateWallpapers([]DesiredWallpaper{{Screen: "HDMI-1", Exec: script, Args: []string{"quick"}, Command: "new-command"}})

	waitFor(t, 2*time.Second, func() bool {
		active, tracked := readActive(manager, "HDMI-1")
		return tracked && active.cmd == owner.cmd && active.command == "new-command"
	})
}

func TestHandoffPromotesCandidateThatOutlivesWindow(t *testing.T) {
	manager := NewManager()
	manager.SetControlSocketHandoff(true)
	manager.handoffTimeout = 200 * time.Millisecond
	cleanupManager(t, manager)

	script := handoffScript(t)
	manager.spawnWallpaper(DesiredWallpaper{Screen: "HDMI-1", Exec: script, Command: "old-command"})

	owner, exists := readActive(manager, "HDMI-1")
	if !exists {
		t.Fatalf("expected owner to be tracked")
	}
	cleanupCommand(t, owner.cmd)

	manager.UpdateWallpapers(desiredWallpaper("HDMI-1", script, "new-command"))

	waitFor(t, 3*time.Second, func() bool {
		active, tracked := readActive(manager, "HDMI-1")
		return tracked && active.cmd != owner.cmd && active.command == "new-command"
	})
}

func TestUpstreamRestartKillsAndReplacesOwner(t *testing.T) {
	manager := NewManager()
	cleanupManager(t, manager)

	ownerScript := writeTestScript(t, "exec sleep 30")
	manager.spawnWallpaper(DesiredWallpaper{Screen: "HDMI-1", Exec: ownerScript, Command: "old-command"})

	owner, exists := readActive(manager, "HDMI-1")
	if !exists {
		t.Fatalf("expected owner to be tracked")
	}

	newScript := writeTestScript(t, "exec sleep 30")
	manager.UpdateWallpapers(desiredWallpaper("HDMI-1", newScript, "new-command"))

	waitFor(t, 2*time.Second, func() bool {
		active, tracked := readActive(manager, "HDMI-1")
		return tracked && active.cmd != owner.cmd && active.command == "new-command"
	})

	waitFor(t, 2*time.Second, func() bool {
		return syscall.Kill(owner.cmd.Process.Pid, 0) != nil
	})
}

func TestHandoffNotUsedForProcessStartedWithHandoffOff(t *testing.T) {
	manager := NewManager()
	manager.handoffTimeout = 200 * time.Millisecond
	cleanupManager(t, manager)

	ownerScript := handoffScript(t)
	manager.spawnWallpaper(DesiredWallpaper{Screen: "HDMI-1", Exec: ownerScript, Command: "old-command"})

	owner, exists := readActive(manager, "HDMI-1")
	if !exists {
		t.Fatalf("expected owner to be tracked")
	}

	manager.SetControlSocketHandoff(true)

	manager.UpdateWallpapers(desiredWallpaper("HDMI-1", ownerScript, "new-command"))

	waitFor(t, 2*time.Second, func() bool {
		active, tracked := readActive(manager, "HDMI-1")
		return tracked && active.cmd != owner.cmd && active.command == "new-command"
	})

	waitFor(t, 2*time.Second, func() bool {
		return syscall.Kill(owner.cmd.Process.Pid, 0) != nil
	})
}

// engineLogScript writes "<label> start <ns>" when it starts. On SIGTERM it takes 500 ms to exit and writes "<label> exit <ns>".
func engineLogScript(t *testing.T, logPath string, label string) string {
	return writeTestScript(t, fmt.Sprintf(`
trap 'sleep 0.5; echo "%[2]s exit $(date +%%s%%N)" >> '\''%[1]s'\''; exit 0' TERM
echo "%[2]s start $(date +%%s%%N)" >> '%[1]s'
sleep 30 &
wait`, logPath, label))
}

// readLogTime returns the nanosecond timestamp of the first log line that starts with label.
func readLogTime(t *testing.T, logPath string, label string) (int64, bool) {
	t.Helper()

	content, err := os.ReadFile(logPath)
	if err != nil {
		return 0, false
	}
	for _, line := range strings.Split(string(content), "\n") {
		fields := strings.Fields(line)
		if len(fields) == 3 && fields[0]+" "+fields[1] == label {
			nanoseconds, err := strconv.ParseInt(fields[2], 10, 64)
			if err != nil {
				t.Fatalf("bad time in log line %q: %v", line, err)
			}
			return nanoseconds, true
		}
	}
	return 0, false
}

func TestRestartStartsNewEngineAfterOldExited(t *testing.T) {
	manager := NewManager()
	cleanupManager(t, manager)
	logPath := filepath.Join(t.TempDir(), "engine.log")

	oldScript := engineLogScript(t, logPath, "old")
	manager.UpdateWallpapers(desiredWallpaper("HDMI-1", oldScript, "old-command"))
	waitFor(t, 5*time.Second, func() bool {
		_, ok := readLogTime(t, logPath, "old start")
		return ok
	})

	newScript := engineLogScript(t, logPath, "new")
	manager.UpdateWallpapers(desiredWallpaper("HDMI-1", newScript, "new-command"))
	waitFor(t, 5*time.Second, func() bool {
		_, ok := readLogTime(t, logPath, "new start")
		return ok
	})
	waitFor(t, 5*time.Second, func() bool {
		_, ok := readLogTime(t, logPath, "old exit")
		return ok
	})

	oldExit, _ := readLogTime(t, logPath, "old exit")
	newStart, _ := readLogTime(t, logPath, "new start")
	if newStart < oldExit {
		t.Fatalf("new engine started %v before the old one exited", time.Duration(oldExit-newStart))
	}
}

func TestRestartKillsEngineThatIgnoresSigterm(t *testing.T) {
	manager := NewManager()
	manager.stopTimeout = 300 * time.Millisecond
	cleanupManager(t, manager)

	readyPath := filepath.Join(t.TempDir(), "ready")
	oldScript := writeTestScript(t, fmt.Sprintf("trap '' TERM\ntouch '%s'\nsleep 30 &\nwait", readyPath))
	manager.spawnWallpaper(DesiredWallpaper{Screen: "HDMI-1", Exec: oldScript, Command: "old-command"})

	owner, exists := readActive(manager, "HDMI-1")
	if !exists {
		t.Fatalf("expected owner to be tracked")
	}
	waitFor(t, 5*time.Second, func() bool {
		_, err := os.Stat(readyPath)
		return err == nil
	})

	newScript := writeTestScript(t, "exec sleep 30")
	start := time.Now()
	manager.UpdateWallpapers(desiredWallpaper("HDMI-1", newScript, "new-command"))
	elapsed := time.Since(start)
	cleanupCommand(t, owner.cmd)

	if elapsed < manager.stopTimeout {
		t.Fatalf("restart returned after %v, before stopTimeout %v", elapsed, manager.stopTimeout)
	}
	select {
	case <-owner.exited:
	default:
		t.Fatalf("old engine still running after restart")
	}
	status, ok := owner.cmd.ProcessState.Sys().(syscall.WaitStatus)
	if !ok || !status.Signaled() || status.Signal() != syscall.SIGKILL {
		t.Fatalf("old engine was not killed with SIGKILL: %v", owner.cmd.ProcessState)
	}
}

func TestNeedsRestart(t *testing.T) {
	base := DesiredWallpaper{
		Exec:             "/engine",
		RestartKey:       "r1",
		Wallpaper:        "wallpaper-a",
		SameWallpaperKey: "k1",
		PropertyNames:    []string{"speed", "color"},
	}

	cases := []struct {
		name string
		next DesiredWallpaper
		want bool
	}{
		{
			name: "exec differs",
			next: withChange(base, func(d *DesiredWallpaper) { d.Exec = "/other-engine" }),
			want: true,
		},
		{
			name: "restart key differs",
			next: withChange(base, func(d *DesiredWallpaper) { d.RestartKey = "r2" }),
			want: true,
		},
		{
			name: "same wallpaper with other same-wallpaper key",
			next: withChange(base, func(d *DesiredWallpaper) { d.SameWallpaperKey = "k2" }),
			want: true,
		},
		{
			name: "same wallpaper with a property name removed",
			next: withChange(base, func(d *DesiredWallpaper) { d.PropertyNames = []string{"speed"} }),
			want: true,
		},
		{
			name: "different wallpaper with other property names",
			next: withChange(base, func(d *DesiredWallpaper) {
				d.Wallpaper = "wallpaper-b"
				d.PropertyNames = []string{"brightness"}
			}),
			want: false,
		},
	}

	for _, testCase := range cases {
		t.Run(testCase.name, func(t *testing.T) {
			if got := needsRestart(base, testCase.next); got != testCase.want {
				t.Fatalf("needsRestart() = %v, want %v", got, testCase.want)
			}
		})
	}
}

func withChange(base DesiredWallpaper, change func(*DesiredWallpaper)) DesiredWallpaper {
	changed := base
	change(&changed)
	return changed
}

func stubStopEngines(t *testing.T) {
	t.Helper()
	original := stopEngines
	stopEngines = func() (bool, error) { return false, nil }
	t.Cleanup(func() { stopEngines = original })
}

// pidScript records its pid in pidPath, then becomes a long sleep.
func pidScript(t *testing.T, pidPath string) string {
	return writeTestScript(t, fmt.Sprintf("echo $$ >> '%s'\nexec sleep 30", pidPath))
}

func readPIDs(pidPath string) []int {
	content, err := os.ReadFile(pidPath)
	if err != nil {
		return nil
	}
	var pids []int
	for _, field := range strings.Fields(string(content)) {
		if pid, err := strconv.Atoi(field); err == nil {
			pids = append(pids, pid)
		}
	}
	return pids
}

func killRecordedPIDs(t *testing.T, pidPath string) {
	t.Cleanup(func() {
		for _, pid := range readPIDs(pidPath) {
			_ = syscall.Kill(pid, syscall.SIGKILL)
		}
	})
}

func processAlive(pid int) bool {
	return syscall.Kill(pid, 0) == nil
}

func waitForPIDs(t *testing.T, pidPath string, count int) {
	t.Helper()
	waitFor(t, 5*time.Second, func() bool { return len(readPIDs(pidPath)) >= count })
}

func assertOnlyEngineAlive(t *testing.T, pidPath string, want int) {
	t.Helper()
	var alive []int
	for _, pid := range readPIDs(pidPath) {
		if processAlive(pid) {
			alive = append(alive, pid)
		}
	}
	if len(alive) != 1 || alive[0] != want {
		t.Fatalf("alive engines %v, want only pid %d", alive, want)
	}
}

func TestKillAllThenUpdateStartsNewEngineAfterOldExited(t *testing.T) {
	stubStopEngines(t)
	manager := NewManager()
	cleanupManager(t, manager)
	logPath := filepath.Join(t.TempDir(), "engine.log")

	manager.UpdateWallpapers(desiredWallpaper("HDMI-1", engineLogScript(t, logPath, "old"), "old-command"))
	waitFor(t, 5*time.Second, func() bool {
		_, ok := readLogTime(t, logPath, "old start")
		return ok
	})

	manager.KillAll()
	manager.UpdateWallpapers(desiredWallpaper("HDMI-1", engineLogScript(t, logPath, "new"), "new-command"))
	waitFor(t, 5*time.Second, func() bool {
		_, ok := readLogTime(t, logPath, "new start")
		return ok
	})
	waitFor(t, 5*time.Second, func() bool {
		_, ok := readLogTime(t, logPath, "old exit")
		return ok
	})

	oldExit, _ := readLogTime(t, logPath, "old exit")
	newStart, _ := readLogTime(t, logPath, "new start")
	if newStart < oldExit {
		t.Fatalf("new engine started %v before the old one exited", time.Duration(oldExit-newStart))
	}
}

func TestRestartWhileHandoffCandidateRunsLeavesOneEngine(t *testing.T) {
	manager := NewManager()
	manager.SetControlSocketHandoff(true)
	manager.handoffTimeout = time.Second
	cleanupManager(t, manager)
	pidPath := filepath.Join(t.TempDir(), "pids")
	killRecordedPIDs(t, pidPath)
	script := pidScript(t, pidPath)

	manager.UpdateWallpapers([]DesiredWallpaper{{Screen: "HDMI-1", Exec: script, Command: "owner"}})
	waitForPIDs(t, pidPath, 1)
	manager.UpdateWallpapers([]DesiredWallpaper{{Screen: "HDMI-1", Exec: script, Command: "candidate"}})
	waitForPIDs(t, pidPath, 2)
	manager.UpdateWallpapers([]DesiredWallpaper{{Screen: "HDMI-1", Exec: script, Command: "restarted", RestartKey: "r2"}})

	restarted, exists := readActive(manager, "HDMI-1")
	if !exists {
		t.Fatalf("expected restarted engine to be tracked")
	}
	waitForPIDs(t, pidPath, 3)
	assertOnlyEngineAlive(t, pidPath, restarted.cmd.Process.Pid)

	time.Sleep(manager.handoffTimeout + 300*time.Millisecond)
	assertOnlyEngineAlive(t, pidPath, restarted.cmd.Process.Pid)
}

func TestKillAllDuringRestartWaitLeavesNoEngine(t *testing.T) {
	stubStopEngines(t)
	manager := NewManager()
	manager.stopTimeout = 5 * time.Second
	cleanupManager(t, manager)
	pidPath := filepath.Join(t.TempDir(), "pids")
	killRecordedPIDs(t, pidPath)

	oldScript := writeTestScript(t, fmt.Sprintf("trap '' TERM\necho $$ >> '%s'\nsleep 30 &\nwait", pidPath))
	manager.UpdateWallpapers(desiredWallpaper("HDMI-1", oldScript, "old-command"))
	waitForPIDs(t, pidPath, 1)

	newScript := pidScript(t, pidPath)
	done := make(chan struct{})
	go func() {
		defer close(done)
		manager.UpdateWallpapers(desiredWallpaper("HDMI-1", newScript, "new-command"))
	}()
	waitFor(t, 5*time.Second, func() bool {
		manager.mutex.Lock()
		defer manager.mutex.Unlock()
		return len(manager.stopping["HDMI-1"]) == 1
	})

	start := time.Now()
	manager.KillAll()
	select {
	case <-done:
	case <-time.After(4 * time.Second):
		t.Fatalf("restart still waiting after KillAll")
	}
	if elapsed := time.Since(start); elapsed >= manager.stopTimeout {
		t.Fatalf("restart ended after %v, not soon after KillAll", elapsed)
	}

	if _, exists := readActive(manager, "HDMI-1"); exists {
		t.Fatalf("no engine should be tracked after KillAll")
	}
	if pids := readPIDs(pidPath); len(pids) != 1 {
		t.Fatalf("new engine was started after KillAll: pids %v", pids)
	}
	for _, pid := range readPIDs(pidPath) {
		if processAlive(pid) {
			t.Fatalf("engine pid %d still alive after KillAll", pid)
		}
	}
}

func TestTwoUpdateWallpapersAtOnceLeaveOneEngine(t *testing.T) {
	manager := NewManager()
	cleanupManager(t, manager)
	pidPath := filepath.Join(t.TempDir(), "pids")
	killRecordedPIDs(t, pidPath)
	firstScript := pidScript(t, pidPath)
	secondScript := pidScript(t, pidPath)

	var group sync.WaitGroup
	group.Add(2)
	go func() {
		defer group.Done()
		manager.UpdateWallpapers(desiredWallpaper("HDMI-1", firstScript, "first-command"))
	}()
	go func() {
		defer group.Done()
		manager.UpdateWallpapers(desiredWallpaper("HDMI-1", secondScript, "second-command"))
	}()
	group.Wait()

	tracked, exists := readActive(manager, "HDMI-1")
	if !exists {
		t.Fatalf("expected one engine to be tracked")
	}
	waitFor(t, 5*time.Second, func() bool {
		for _, pid := range readPIDs(pidPath) {
			if pid == tracked.cmd.Process.Pid {
				return true
			}
		}
		return false
	})
	assertOnlyEngineAlive(t, pidPath, tracked.cmd.Process.Pid)
}

func TestUpdatePreviewWaitsForOldPreview(t *testing.T) {
	manager := NewManager()
	cleanupManager(t, manager)
	logPath := filepath.Join(t.TempDir(), "engine.log")

	manager.UpdatePreview(engineLogScript(t, logPath, "old"), nil, "old-preview")
	waitFor(t, 5*time.Second, func() bool {
		_, ok := readLogTime(t, logPath, "old start")
		return ok
	})

	manager.UpdatePreview(engineLogScript(t, logPath, "new"), nil, "new-preview")
	waitFor(t, 5*time.Second, func() bool {
		_, ok := readLogTime(t, logPath, "new start")
		return ok
	})
	waitFor(t, 5*time.Second, func() bool {
		_, ok := readLogTime(t, logPath, "old exit")
		return ok
	})

	oldExit, _ := readLogTime(t, logPath, "old exit")
	newStart, _ := readLogTime(t, logPath, "new start")
	if newStart < oldExit {
		t.Fatalf("new preview started %v before the old one exited", time.Duration(oldExit-newStart))
	}
}

func TestAllPausedNeedsWallpaperAndIgnoresPreview(t *testing.T) {
	manager := NewManager()
	cleanupManager(t, manager)

	if manager.AllPaused() {
		t.Fatalf("AllPaused must be false with nothing running")
	}

	script := handoffScript(t)
	manager.spawnWallpaper(DesiredWallpaper{Screen: "HDMI-1", Exec: script, Command: "wallpaper"})
	manager.spawnWallpaper(DesiredWallpaper{Screen: previewScreen, Exec: script, Command: "preview"})
	if manager.AllPaused() {
		t.Fatalf("AllPaused must be false while playing")
	}

	manager.SetPaused(true)
	if !manager.AllPaused() {
		t.Fatalf("AllPaused must be true after SetPaused(true)")
	}
	if active, _ := readActive(manager, previewScreen); active.command != "preview" {
		t.Fatalf("preview was not tracked")
	}
	manager.mutex.Lock()
	previewPaused := manager.activeWallpapers[previewScreen].Paused
	manager.mutex.Unlock()
	if previewPaused {
		t.Fatalf("SetPaused must not pause the preview")
	}
}

func TestOnChangeCallbackMayCallAllPausedWithoutDeadlock(t *testing.T) {
	manager := NewManager()
	cleanupManager(t, manager)

	calls := make(chan bool, 16)
	manager.OnChange(func() { calls <- manager.AllPaused() })

	script := handoffScript(t)
	manager.spawnWallpaper(DesiredWallpaper{Screen: "HDMI-1", Exec: script, Command: "wallpaper"})
	manager.SetPaused(true)

	select {
	case <-calls:
	case <-time.After(2 * time.Second):
		t.Fatalf("OnChange callback did not run")
	}
	deadline := time.After(2 * time.Second)
	for {
		select {
		case paused := <-calls:
			if paused {
				return
			}
		case <-deadline:
			t.Fatalf("OnChange callback never saw the paused state")
		}
	}
}

func TestHandoffWhilePausedKeepsPausedOwner(t *testing.T) {
	manager := NewManager()
	manager.SetControlSocketHandoff(true)
	cleanupManager(t, manager)

	script := handoffScript(t)
	manager.spawnWallpaper(DesiredWallpaper{Screen: "HDMI-1", Exec: script, Command: "old-command"})
	owner, exists := readActive(manager, "HDMI-1")
	if !exists {
		t.Fatalf("expected owner to be tracked")
	}
	cleanupCommand(t, owner.cmd)
	manager.SetPaused(true)

	manager.UpdateWallpapers([]DesiredWallpaper{{Screen: "HDMI-1", Exec: script, Args: []string{"quick"}, Command: "new-command"}})

	waitFor(t, 2*time.Second, func() bool {
		active, tracked := readActive(manager, "HDMI-1")
		return tracked && active.command == "new-command"
	})
	if !manager.AllPaused() {
		t.Fatalf("a live handoff must keep the paused state of the owner")
	}
}
