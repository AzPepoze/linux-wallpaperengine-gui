package launcher

import (
	"bufio"
	"io"
	"os"
	"os/exec"
	"path/filepath"
	"strings"
	"sync"

	"linux-wallpaperengine-gui/src/backend/internal/config"
	"linux-wallpaperengine-gui/src/backend/internal/logger"
	"linux-wallpaperengine-gui/src/backend/internal/platform/requirements"
)

// ============================
// Config
// ============================

const (
	qtBinaryName      = "linux-wallpaperengine-gui-qt"
	qtBinaryEnv       = "LWPE_GUI_QT_UI"
	legacyQtBinaryEnv = "LWEG_QT_UI"
	initialViewEnv    = "LWPE_GUI_INITIAL_VIEW"
)

// ============================
// Types
// ============================

type target struct {
	name string
	args []string
	env  []string
	log  func(string)
}

// ============================
// State
// ============================

// mu guards every variable below.
var (
	mu         sync.Mutex
	uiProcess  *os.Process
	closing    bool
	reopenView *string
	showWindow func()
)

// qtProblems is replaced in tests, which run on machines without Qt.
var qtProblems = func() []requirements.Problem {
	return requirements.NewChecker(requirements.DefaultDeps()).QtProblems()
}

// ============================
// Helpers
// ============================

func IsRunning() bool {
	mu.Lock()
	defer mu.Unlock()
	return uiProcess != nil
}

func IsWaylandSession() bool {
	sessionType := strings.ToLower(os.Getenv("XDG_SESSION_TYPE"))
	waylandDisplay := os.Getenv("WAYLAND_DISPLAY")
	return sessionType == "wayland" || waylandDisplay != ""
}

func hasArgument(name string) bool {
	for _, arg := range os.Args {
		if arg == name {
			return true
		}
	}
	return false
}

func envWithLegacyFallback(name, legacyName string) string {
	if value := os.Getenv(name); value != "" {
		return value
	}
	return os.Getenv(legacyName)
}

func qtTarget(executable string, wayland bool, view string) target {
	path := envWithLegacyFallback(qtBinaryEnv, legacyQtBinaryEnv)
	if path == "" {
		path = filepath.Join(filepath.Dir(executable), qtBinaryName)
	}
	platform := "xcb"
	if wayland {
		platform = "wayland"
	}
	env := []string{"INTERNAL_START=true", "QT_QPA_PLATFORM=" + platform}
	if view != "" {
		env = append(env, initialViewEnv+"="+view)
	}
	return target{
		name: path,
		env:  env,
		log:  logger.QtLog,
	}
}

// qtBlocker explains why the Qt UI cannot start, or returns "" when it can.
func qtBlocker(qt target) string {
	return qtBlockerWith(qt.name, qtProblems())
}

func qtBlockerWith(binaryPath string, problems []requirements.Problem) string {
	if _, err := os.Stat(binaryPath); err != nil {
		return "Qt UI binary not found at " + binaryPath
	}
	var messages []string
	for _, problem := range problems {
		messages = append(messages, problem.Message)
	}
	return strings.Join(messages, "; ")
}

// launchPlan returns the Qt target to run, or an empty target plus the blocker
// when Qt cannot start. There is no fallback UI.
func launchPlan(qt target, blocker string) (target, string) {
	if blocker != "" {
		return target{}, blocker
	}
	return qt, ""
}

// plannedQtTarget builds the Qt target from the config and the session.
func plannedQtTarget(view string) target {
	conf, _ := config.GetConfig()
	executable, _ := os.Executable()
	wayland := conf.NativeWayland || hasArgument("--native-wayland")
	logger.Printf("Configuring UI platform: wayland=%v (NativeWayland: %v)", wayland, conf.NativeWayland)
	return qtTarget(executable, wayland, view)
}

func run(launch target) {
	cmd := exec.Command(launch.name, launch.args...)
	cmd.Env = append(os.Environ(), launch.env...)

	stdout, _ := cmd.StdoutPipe()
	stderr, _ := cmd.StderrPipe()

	logger.Printf("Starting UI: %s %s", launch.name, strings.Join(launch.args, " "))
	if err := cmd.Start(); err != nil {
		logger.Error("Failed to start UI: %v", err)
		return
	}

	uiProcess = cmd.Process
	logger.Printf("UI started (PID: %d)", uiProcess.Pid)

	go pipeLines(stdout, launch.log)
	go pipeLines(stderr, launch.log)
	go waitForExit(cmd)
}

// waitForExit runs in its own goroutine. When the UI it started exits, it
// clears the state and starts again if a reopen was asked meanwhile.
func waitForExit(cmd *exec.Cmd) {
	err := cmd.Wait()
	logger.Printf("UI process exited: %v", err)
	reopen := clearExited(cmd.Process)
	if reopen != nil {
		StartWithView(*reopen)
	}
}

// clearExited forgets exited when it is still the current UI process. It
// returns the view to reopen, or nil.
func clearExited(exited *os.Process) *string {
	mu.Lock()
	defer mu.Unlock()
	if uiProcess != exited {
		return nil
	}
	uiProcess = nil
	closing = false
	reopen := reopenView
	reopenView = nil
	return reopen
}

func pipeLines(reader io.Reader, log func(string)) {
	scanner := bufio.NewScanner(reader)
	for scanner.Scan() {
		log(scanner.Text())
	}
}

// ============================
// Main logic
// ============================

// Open shows the UI window. It starts the UI when none runs ("starting"), asks
// a closing UI to open again on view ("reopening"), or shows the running window
// ("already_running").
func Open(view string) string {
	mu.Lock()
	status, show := openLocked(view)
	mu.Unlock()
	if show != nil {
		show()
	}
	return status
}

// openLocked needs mu held. It returns the status and the window callback to
// call after mu is released.
func openLocked(view string) (string, func()) {
	if uiProcess == nil {
		startLocked(view)
		return "starting", nil
	}
	if closing {
		reopenView = &view
		return "reopening", nil
	}
	return "already_running", showWindow
}

// MarkClosing records that the running UI is closing to the tray.
func MarkClosing() {
	mu.Lock()
	defer mu.Unlock()
	if uiProcess != nil {
		closing = true
	}
}

// SetShowWindow sets the function that shows the running window.
func SetShowWindow(show func()) {
	mu.Lock()
	defer mu.Unlock()
	showWindow = show
}

// Start launches the Qt UI. When Qt cannot start, nothing is launched and the
// backend/tray keep running; the reason is logged, and the startup checks in
// internal/app show it in a pop-up only when the Qt UI cannot start.
func Start() {
	start("")
}

// StartBlocker returns why the Qt UI cannot start, or "" when it can.
func StartBlocker() string {
	return qtBlocker(plannedQtTarget(""))
}

// StartWithView launches the Qt UI opened on the given view (for example "settings").
func StartWithView(view string) {
	start(view)
}

func start(view string) {
	mu.Lock()
	defer mu.Unlock()
	startLocked(view)
}

// startLocked needs mu held.
func startLocked(view string) {
	if uiProcess != nil {
		return
	}

	qtLaunch := plannedQtTarget(view)
	launch, blocker := launchPlan(qtLaunch, qtBlocker(qtLaunch))
	if blocker != "" {
		logger.Printf("Qt UI not started: %s", blocker)
		return
	}
	run(launch)
}

func Stop() {
	mu.Lock()
	defer mu.Unlock()
	if uiProcess != nil {
		logger.Println("Stopping UI process...")
		if err := uiProcess.Kill(); err != nil {
			logger.Printf("Error killing UI process: %v", err)
		}
	}
	uiProcess = nil
	closing = false
	reopenView = nil
}
