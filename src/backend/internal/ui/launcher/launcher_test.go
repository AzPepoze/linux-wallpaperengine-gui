package launcher

import (
	"os"
	"path/filepath"
	"strings"
	"sync"
	"sync/atomic"
	"testing"
	"time"

	"linux-wallpaperengine-gui/src/backend/internal/config"
	"linux-wallpaperengine-gui/src/backend/internal/platform/requirements"
	"linux-wallpaperengine-gui/src/backend/internal/testutil"
)

func TestMain(m *testing.M) {
	qtProblems = func() []requirements.Problem { return nil }
	os.Exit(testutil.RunMain(m, config.InitPaths))
}

func writeFakeQtBinary(t *testing.T) string {
	t.Helper()
	path := filepath.Join(t.TempDir(), qtBinaryName)
	if err := os.WriteFile(path, []byte("fake qt binary\n"), 0755); err != nil {
		t.Fatal(err)
	}
	return path
}

func TestLaunchPlanQtPresent(t *testing.T) {
	binaryPath := writeFakeQtBinary(t)
	qt := target{name: binaryPath}

	blocker := qtBlockerWith(qt.name, nil)
	launch, reason := launchPlan(qt, blocker)
	if blocker != "" || reason != "" {
		t.Fatalf("present Qt: blocker=%q reason=%q, want both empty", blocker, reason)
	}
	if launch.name != binaryPath {
		t.Fatalf("present Qt: launch.name=%q, want %q", launch.name, binaryPath)
	}
}

func TestLaunchPlanQtMissing(t *testing.T) {
	binaryPath := filepath.Join(t.TempDir(), "missing", qtBinaryName)
	qt := target{name: binaryPath}

	blocker := qtBlockerWith(qt.name, nil)
	wantBlocker := "Qt UI binary not found at " + binaryPath
	launch, reason := launchPlan(qt, blocker)
	if blocker != wantBlocker || reason != wantBlocker {
		t.Fatalf("missing Qt: blocker=%q reason=%q, want %q", blocker, reason, wantBlocker)
	}
	if launch.name != "" {
		t.Fatalf("missing Qt: launch.name=%q, want no launch (empty)", launch.name)
	}
}

func TestLaunchPlanQtTooOld(t *testing.T) {
	binaryPath := writeFakeQtBinary(t)
	qt := target{name: binaryPath}
	problems := []requirements.Problem{{
		Kind:    requirements.KindQt,
		Message: "Qt 6.4.2 found, 6.5 or newer needed",
	}}

	blocker := qtBlockerWith(qt.name, problems)
	wantBlocker := "Qt 6.4.2 found, 6.5 or newer needed"
	launch, reason := launchPlan(qt, blocker)
	if blocker != wantBlocker || reason != wantBlocker {
		t.Fatalf("too-old Qt: blocker=%q reason=%q, want %q", blocker, reason, wantBlocker)
	}
	if launch.name != "" {
		t.Fatalf("too-old Qt: launch.name=%q, want no launch (empty)", launch.name)
	}
}

func TestStartBlockerNamesMissingBinary(t *testing.T) {
	binaryPath := filepath.Join(t.TempDir(), "missing", qtBinaryName)
	t.Setenv(qtBinaryEnv, binaryPath)

	if blocker := StartBlocker(); !strings.Contains(blocker, binaryPath) {
		t.Fatalf("StartBlocker() = %q, want it to name %q", blocker, binaryPath)
	}
}

func TestStartBlockerEmptyWhenQtCanStart(t *testing.T) {
	t.Setenv(qtBinaryEnv, writeFakeQtBinary(t))

	if blocker := StartBlocker(); blocker != "" {
		t.Fatalf("StartBlocker() = %q, want empty", blocker)
	}
}

// ============================
// Fake UI helpers
// ============================

const (
	settleDelay  = 150 * time.Millisecond
	startTimeout = 3 * time.Second
)

// setupFakeUI makes the launcher run a shell script that logs one line per
// start (the initial view, or "none") and then sleeps for sleepSeconds.
func setupFakeUI(t *testing.T, sleepSeconds string) string {
	t.Helper()
	logPath := filepath.Join(t.TempDir(), "starts.log")
	script := "#!/bin/sh\necho \"${LWPE_GUI_INITIAL_VIEW:-none}\" >> '" + logPath + "'\nexec sleep " + sleepSeconds + "\n"
	binaryPath := filepath.Join(t.TempDir(), qtBinaryName)
	if err := os.WriteFile(binaryPath, []byte(script), 0755); err != nil {
		t.Fatal(err)
	}
	t.Setenv(qtBinaryEnv, binaryPath)
	t.Cleanup(func() {
		Stop()
		SetShowWindow(nil)
	})
	return logPath
}

func readStarts(t *testing.T, logPath string) []string {
	t.Helper()
	data, err := os.ReadFile(logPath)
	if err != nil {
		return nil
	}
	return strings.Fields(string(data))
}

// waitForStarts polls until want starts are logged and returns them.
func waitForStarts(t *testing.T, logPath string, want int) []string {
	t.Helper()
	deadline := time.Now().Add(startTimeout)
	for time.Now().Before(deadline) {
		if starts := readStarts(t, logPath); len(starts) >= want {
			return starts
		}
		time.Sleep(20 * time.Millisecond)
	}
	t.Fatalf("UI starts: got %v, want %d", readStarts(t, logPath), want)
	return nil
}

func currentProcess() *os.Process {
	mu.Lock()
	defer mu.Unlock()
	return uiProcess
}

func currentReopenView() *string {
	mu.Lock()
	defer mu.Unlock()
	return reopenView
}

// ============================
// Open and reopen logic
// ============================

func TestOpenConcurrentStartsOneProcess(t *testing.T) {
	logPath := setupFakeUI(t, "2")

	const calls = 2
	statuses := make(chan string, calls)
	var wg sync.WaitGroup
	for range calls {
		wg.Add(1)
		go func() {
			defer wg.Done()
			statuses <- Open("")
		}()
	}
	wg.Wait()
	close(statuses)

	counts := map[string]int{}
	for status := range statuses {
		counts[status]++
	}
	if counts["starting"] != 1 || counts["already_running"] != 1 {
		t.Fatalf("concurrent Open statuses: %v, want one starting and one already_running", counts)
	}
	waitForStarts(t, logPath, 1)
	time.Sleep(settleDelay)
	if starts := readStarts(t, logPath); len(starts) != 1 {
		t.Fatalf("concurrent Open started %d processes, want 1", len(starts))
	}
}

func TestOpenAfterMarkClosingReopensWhenOldExits(t *testing.T) {
	logPath := setupFakeUI(t, "0.3")

	if status := Open(""); status != "starting" {
		t.Fatalf("first Open = %q, want starting", status)
	}
	MarkClosing()
	if status := Open("settings"); status != "reopening" {
		t.Fatalf("Open while closing = %q, want reopening", status)
	}
	starts := waitForStarts(t, logPath, 2)
	if starts[0] != "none" || starts[1] != "settings" {
		t.Fatalf("UI starts = %v, want [none settings]", starts)
	}
	if !IsRunning() {
		t.Fatal("reopened UI is not running")
	}
}

func TestOpenWhileRunningShowsWindow(t *testing.T) {
	logPath := setupFakeUI(t, "2")
	var shown atomic.Int32
	SetShowWindow(func() { shown.Add(1) })

	if status := Open(""); status != "starting" {
		t.Fatalf("first Open = %q, want starting", status)
	}
	if status := Open(""); status != "already_running" {
		t.Fatalf("second Open = %q, want already_running", status)
	}
	if status := Open("settings"); status != "already_running" {
		t.Fatalf("third Open = %q, want already_running", status)
	}
	if got := shown.Load(); got != 2 {
		t.Fatalf("showWindow called %d times, want 2", got)
	}
	waitForStarts(t, logPath, 1)
	time.Sleep(settleDelay)
	if starts := readStarts(t, logPath); len(starts) != 1 {
		t.Fatalf("running UI was started again: %v", starts)
	}
}

func TestStopThenStartIgnoresLateExit(t *testing.T) {
	logPath := setupFakeUI(t, "2")

	Start()
	oldProcess := currentProcess()
	if oldProcess == nil {
		t.Fatal("first Start did not run a UI")
	}
	waitForStarts(t, logPath, 1)
	Stop()
	Start()
	time.Sleep(settleDelay)

	newProcess := currentProcess()
	if newProcess == nil || newProcess == oldProcess {
		t.Fatalf("after Stop and Start: current process %v, want a new running one", newProcess)
	}
	if starts := readStarts(t, logPath); len(starts) != 2 {
		t.Fatalf("UI starts = %v, want 2", starts)
	}
}

func TestStopAfterReopenRequestStartsNothing(t *testing.T) {
	logPath := setupFakeUI(t, "2")

	if status := Open(""); status != "starting" {
		t.Fatalf("first Open = %q, want starting", status)
	}
	waitForStarts(t, logPath, 1)
	MarkClosing()
	if status := Open("settings"); status != "reopening" {
		t.Fatalf("Open while closing = %q, want reopening", status)
	}
	Stop()
	time.Sleep(settleDelay)

	if IsRunning() {
		t.Fatal("UI is running after Stop")
	}
	if view := currentReopenView(); view != nil {
		t.Fatalf("reopenView = %q after Stop, want nil", *view)
	}
	if starts := readStarts(t, logPath); len(starts) != 1 {
		t.Fatalf("UI starts = %v, want only the first one", starts)
	}
}
