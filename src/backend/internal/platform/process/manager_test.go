package process

import (
	"fmt"
	"os"
	"os/exec"
	"path/filepath"
	"strconv"
	"strings"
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
