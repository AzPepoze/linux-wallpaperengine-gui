package launcher

import (
	"bufio"
	"io"
	"os"
	"os/exec"
	"path/filepath"
	"strings"

	"linux-wallpaperengine-gui/src/backend/internal/config"
	"linux-wallpaperengine-gui/src/backend/internal/logger"
	"linux-wallpaperengine-gui/src/backend/internal/platform/requirements"
)

// ============================
// Config
// ============================

const (
	qtBinaryName = "linux-wallpaperengine-gui-qt"
	qtBinaryEnv  = "LWEG_QT_UI"
	devElectron  = "bun"
	prodAppName  = "linux-wallpaperengine-gui"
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

var uiProcess *os.Process

// ============================
// Helpers
// ============================

func IsRunning() bool {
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

// chooseBackend returns the UI to start and, when it differs from the request, the reason.
// An empty result means no UI can start.
func chooseBackend(requested, qtBlocker string, electronAvailable bool) (string, string) {
	if requested != config.UIBackendQt {
		return config.UIBackendElectron, ""
	}
	if qtBlocker == "" {
		return config.UIBackendQt, ""
	}
	if electronAvailable {
		return config.UIBackendElectron, qtBlocker
	}
	return "", qtBlocker
}

func electronTarget(executable string, wayland bool) (target, bool) {
	platform := "x11"
	if wayland {
		platform = "wayland"
	}
	env := []string{"INTERNAL_START=true"}
	appDir := filepath.Dir(executable)

	if filepath.Base(appDir) != "resources" {
		logger.Println("Dev mode detected, running via bun...")
		_, err := exec.LookPath(devElectron)
		return target{name: devElectron, args: []string{"run", "dev:frontend"}, env: env, log: logger.ElectronLog}, err == nil
	}

	logger.Println("Production mode detected...")
	name := filepath.Join(appDir, "..", prodAppName)
	if _, err := os.Stat(name); os.IsNotExist(err) {
		name = filepath.Join(appDir, prodAppName)
	}
	_, err := os.Stat(name)
	return target{name: name, args: []string{"--ozone-platform=" + platform}, env: env, log: logger.ElectronLog}, err == nil
}

func qtTarget(executable string, wayland bool) target {
	path := os.Getenv(qtBinaryEnv)
	if path == "" {
		path = filepath.Join(filepath.Dir(executable), qtBinaryName)
	}
	platform := "xcb"
	if wayland {
		platform = "wayland"
	}
	return target{
		name: path,
		env:  []string{"INTERNAL_START=true", "QT_QPA_PLATFORM=" + platform},
		log:  logger.QtLog,
	}
}

// qtBlocker explains why the Qt UI cannot start, or returns "" when it can.
func qtBlocker(qt target) string {
	if _, err := os.Stat(qt.name); err != nil {
		return "Qt UI binary not found at " + qt.name
	}
	checker := requirements.NewChecker(requirements.DefaultDeps())
	var messages []string
	for _, problem := range checker.QtProblems() {
		messages = append(messages, problem.Message)
	}
	return strings.Join(messages, "; ")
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

	go func() {
		err := cmd.Wait()
		logger.Printf("UI process exited: %v", err)
		uiProcess = nil
	}()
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

// Start launches the UI chosen by the uiBackend config. Qt falls back to Electron when it cannot run.
func Start() {
	if uiProcess != nil {
		return
	}

	conf, _ := config.GetConfig()
	executable, _ := os.Executable()
	wayland := conf.NativeWayland || hasArgument("--native-wayland")
	logger.Printf("Configuring UI platform: wayland=%v (NativeWayland: %v)", wayland, conf.NativeWayland)

	electronLaunch, electronAvailable := electronTarget(executable, wayland)
	qtLaunch := qtTarget(executable, wayland)

	var qtReason string
	if conf.UIBackend == config.UIBackendQt {
		qtReason = qtBlocker(qtLaunch)
	}

	choice, fallbackReason := chooseBackend(conf.UIBackend, qtReason, electronAvailable)
	if fallbackReason != "" {
		logger.Printf("Qt UI not started, falling back to Electron: %s", fallbackReason)
	}

	switch choice {
	case config.UIBackendQt:
		run(qtLaunch)
	case config.UIBackendElectron:
		run(electronLaunch)
	default:
		logger.Error("No UI can be started: %s", fallbackReason)
	}
}

func Stop() {
	if uiProcess != nil {
		logger.Println("Stopping UI process...")
		if err := uiProcess.Kill(); err != nil {
			logger.Printf("Error killing UI process: %v", err)
		}
		uiProcess = nil
	}
}
