package process

import (
	"bufio"
	"io"
	"os/exec"
	"strings"
	"sync"
	"syscall"
	"time"

	"linux-wallpaperengine-gui/src/backend/internal/logger"
)

// handoffWindow is how long a handoff candidate may run before it is treated as the new owner.
const handoffWindow = 1500 * time.Millisecond

// defaultStopTimeout is how long a restarted engine gets to exit after SIGTERM before SIGKILL.
const defaultStopTimeout = 3 * time.Second

const previewScreen = "__PREVIEW__"

type ActiveWallpaper struct {
	Cmd     *exec.Cmd
	Desired DesiredWallpaper
	// SupportsHandoff is true when the process was started while live handoff was on.
	SupportsHandoff bool
	// exited is closed after the process has exited and been untracked.
	exited <-chan struct{}
}

// DesiredWallpaper is one engine process that should be running, and what decides between a live handoff and a restart.
type DesiredWallpaper struct {
	Screen  string
	Exec    string
	Args    []string
	Command string

	Wallpaper string
	// RestartKey changes when a running engine can't take the change.
	RestartKey string
	// SameWallpaperKey is compared only while Wallpaper stays the same.
	SameWallpaperKey string
	PropertyNames    []string
}

type Manager struct {
	activeWallpapers map[string]*ActiveWallpaper
	mutex            sync.Mutex
	// updateMutex keeps UpdateWallpapers calls apart, because mutex is released while a restart waits.
	updateMutex          sync.Mutex
	controlSocketHandoff bool
	handoffTimeout       time.Duration
	stopTimeout          time.Duration
}

func NewManager() *Manager {
	return &Manager{
		activeWallpapers: make(map[string]*ActiveWallpaper),
		handoffTimeout:   handoffWindow,
		stopTimeout:      defaultStopTimeout,
	}
}

// SetControlSocketHandoff enables live handoff for engines with a control socket.
func (manager *Manager) SetControlSocketHandoff(enabled bool) {
	manager.mutex.Lock()
	defer manager.mutex.Unlock()

	if manager.controlSocketHandoff == enabled {
		return
	}
	manager.controlSocketHandoff = enabled
	if enabled {
		logger.Printf("Engine control-socket handoff enabled")
	} else {
		logger.Printf("Engine control-socket handoff disabled")
	}
}

func (manager *Manager) UpdateWallpapers(desiredWallpapers []DesiredWallpaper) {
	manager.updateMutex.Lock()
	defer manager.updateMutex.Unlock()

	manager.mutex.Lock()
	manager.killRemovedScreens(desiredWallpapers)
	restarts := manager.applyDesiredWallpapers(desiredWallpapers)
	manager.mutex.Unlock()

	manager.restartWallpapers(restarts)
}

// killRemovedScreens stops engines whose screen is no longer wanted; it does not wait for them.
func (manager *Manager) killRemovedScreens(desiredWallpapers []DesiredWallpaper) {
	desiredScreens := make(map[string]bool)
	for _, desiredWallpaper := range desiredWallpapers {
		desiredScreens[desiredWallpaper.Screen] = true
	}

	for screen := range manager.activeWallpapers {
		if screen == previewScreen {
			continue
		}
		if !desiredScreens[screen] {
			manager.killWallpaperInternal(screen)
		}
	}
}

// applyDesiredWallpapers keeps, hands off or spawns each wallpaper and returns those that must restart.
func (manager *Manager) applyDesiredWallpapers(desiredWallpapers []DesiredWallpaper) []DesiredWallpaper {
	var restarts []DesiredWallpaper
	for _, desiredWallpaper := range desiredWallpapers {
		active, exists := manager.activeWallpapers[desiredWallpaper.Screen]
		if !exists {
			logger.Printf("Starting wallpaper for %s... (%s %v)", desiredWallpaper.Screen, desiredWallpaper.Exec, desiredWallpaper.Args)
			manager.spawnWallpaper(desiredWallpaper)
			continue
		}

		if active.Desired.Command == desiredWallpaper.Command {
			logger.Printf("Wallpaper for %s is already running.", desiredWallpaper.Screen)
			continue
		}

		if manager.controlSocketHandoff && active.SupportsHandoff && !needsRestart(active.Desired, desiredWallpaper) {
			logger.Printf("Handing off wallpaper for %s...", desiredWallpaper.Screen)
			if manager.handoffWallpaper(active, desiredWallpaper) {
				continue
			}
			logger.Printf("Handoff for %s could not start; falling back to restart", desiredWallpaper.Screen)
		}

		restarts = append(restarts, desiredWallpaper)
	}
	return restarts
}

// needsRestart reports whether a running engine cannot take the next wallpaper by live handoff.
func needsRestart(current, next DesiredWallpaper) bool {
	if current.Exec != next.Exec || current.RestartKey != next.RestartKey {
		return true
	}
	if current.Wallpaper != next.Wallpaper {
		return false
	}
	if current.SameWallpaperKey != next.SameWallpaperKey {
		return true
	}
	return anyNameMissing(current.PropertyNames, next.PropertyNames)
}

func anyNameMissing(names []string, nextNames []string) bool {
	present := make(map[string]bool, len(nextNames))
	for _, name := range nextNames {
		present[name] = true
	}
	for _, name := range names {
		if !present[name] {
			return true
		}
	}
	return false
}

// restartWallpapers stops all old engines together, waits for them, then starts the new ones.
func (manager *Manager) restartWallpapers(restarts []DesiredWallpaper) {
	if len(restarts) == 0 {
		return
	}

	manager.mutex.Lock()
	stopped := make([]*ActiveWallpaper, 0, len(restarts))
	for _, desiredWallpaper := range restarts {
		logger.Printf("Updating wallpaper for %s...", desiredWallpaper.Screen)
		if active := manager.killWallpaperInternal(desiredWallpaper.Screen); active != nil {
			stopped = append(stopped, active)
		}
	}
	manager.mutex.Unlock()

	manager.waitForStopped(stopped)

	manager.mutex.Lock()
	defer manager.mutex.Unlock()
	for _, desiredWallpaper := range restarts {
		logger.Printf("Starting wallpaper for %s... (%s %v)", desiredWallpaper.Screen, desiredWallpaper.Exec, desiredWallpaper.Args)
		manager.spawnWallpaper(desiredWallpaper)
	}
}

// waitForStopped waits for every stopped engine to exit within one shared stopTimeout, then SIGKILLs the rest.
// It must be called without manager.mutex held, because each exit needs it.
func (manager *Manager) waitForStopped(stopped []*ActiveWallpaper) {
	deadline := make(chan struct{})
	timer := time.AfterFunc(manager.stopTimeout, func() { close(deadline) })
	defer timer.Stop()

	for _, active := range stopped {
		select {
		case <-active.exited:
		case <-deadline:
		}
	}

	for _, active := range stopped {
		if hasExited(active.exited) {
			continue
		}
		logger.Printf("Engine did not exit within %v; killing it", manager.stopTimeout)
		signalProcessGroup(active.Cmd, syscall.SIGKILL)
		<-active.exited
	}
}

func hasExited(exited <-chan struct{}) bool {
	select {
	case <-exited:
		return true
	default:
		return false
	}
}

// handoffWallpaper spawns a transient candidate to crossfade; false if it won't start.
func (manager *Manager) handoffWallpaper(owner *ActiveWallpaper, desired DesiredWallpaper) bool {
	candidate, exited, err := manager.spawnProcess(desired.Screen, desired.Exec, desired.Args)
	if err != nil {
		logger.Printf("Failed to spawn handoff candidate for %s: %v", desired.Screen, err)
		return false
	}

	go manager.watchHandoffCandidate(owner, desired, candidate, exited)
	return true
}

// watchHandoffCandidate resolves the handoff without blocking: a quick exit means
// the crossfade ran, outliving the window means the candidate is the new owner.
func (manager *Manager) watchHandoffCandidate(owner *ActiveWallpaper, desired DesiredWallpaper, candidate *exec.Cmd, exited <-chan struct{}) {
	screen := desired.Screen
	select {
	case <-exited:
		manager.mutex.Lock()
		if current, exists := manager.activeWallpapers[screen]; exists && current == owner {
			current.Desired = desired
		}
		manager.mutex.Unlock()
		logger.Printf("Wallpaper handoff succeeded for %s", screen)

	case <-time.After(manager.handoffTimeout):
		manager.mutex.Lock()
		current, exists := manager.activeWallpapers[screen]
		if exists && current != owner {
			// Owner changed mid-handoff; this candidate is stale.
			manager.mutex.Unlock()
			terminateProcess(candidate)
			<-exited
			logger.Printf("Discarded stale handoff candidate for %s", screen)
			return
		}

		delete(manager.activeWallpapers, screen)
		manager.activeWallpapers[screen] = &ActiveWallpaper{Cmd: candidate, Desired: desired, SupportsHandoff: true, exited: exited}
		manager.mutex.Unlock()
		logger.Printf("Handoff candidate for %s is still running; promoted it to owner", screen)
	}
}

// killWallpaperInternal sends SIGTERM and untracks the engine; it returns the untracked engine, or nil.
func (manager *Manager) killWallpaperInternal(screen string) *ActiveWallpaper {
	active, exists := manager.activeWallpapers[screen]
	if !exists {
		return nil
	}

	logger.Printf("Killing wallpaper for %s", screen)
	terminateProcess(active.Cmd)
	delete(manager.activeWallpapers, screen)
	return active
}

// terminateProcess kills the process group, falling back to the process itself.
func terminateProcess(command *exec.Cmd) {
	signalProcessGroup(command, syscall.SIGTERM)
}

// signalProcessGroup sends signal to the process group, falling back to killing the process itself.
func signalProcessGroup(command *exec.Cmd, signal syscall.Signal) {
	if command == nil || command.Process == nil {
		return
	}

	processGroupID, err := syscall.Getpgid(command.Process.Pid)
	if err == nil {
		if err := syscall.Kill(-processGroupID, signal); err != nil {
			logger.Printf("Error killing process group: %v", err)
		}
		return
	}
	if err := command.Process.Kill(); err != nil {
		logger.Printf("Error killing process: %v", err)
	}
}

func (manager *Manager) KillByFolderName(folderName string) {
	manager.mutex.Lock()
	defer manager.mutex.Unlock()

	for screen, active := range manager.activeWallpapers {
		if strings.Contains(active.Desired.Command, folderName) {
			logger.Printf("Killing wallpaper with folder name %s on screen %s", folderName, screen)
			manager.killWallpaperInternal(screen)
		}
	}
}

// spawnWallpaper starts the engine and tracks it; the caller must hold manager.mutex.
func (manager *Manager) spawnWallpaper(desired DesiredWallpaper) {
	command, exited, err := manager.spawnProcess(desired.Screen, desired.Exec, desired.Args)
	if err != nil {
		logger.Printf("Failed to spawn wallpaper for %s: %v", desired.Screen, err)
		return
	}

	manager.activeWallpapers[desired.Screen] = &ActiveWallpaper{
		Cmd:             command,
		Desired:         desired,
		SupportsHandoff: manager.controlSocketHandoff,
		exited:          exited,
	}
}

// spawnProcess starts a command in its own process group with streamed output.
// Its single Wait untracks the process and closes exited, so no other code calls Wait.
func (manager *Manager) spawnProcess(screen string, execPath string, args []string) (*exec.Cmd, <-chan struct{}, error) {
	command := exec.Command(execPath, args...)
	command.SysProcAttr = &syscall.SysProcAttr{Setpgid: true}

	stdout, err := command.StdoutPipe()
	if err != nil {
		return nil, nil, err
	}
	stderr, err := command.StderrPipe()
	if err != nil {
		return nil, nil, err
	}

	if err := command.Start(); err != nil {
		return nil, nil, err
	}

	go manager.captureOutput(screen, stdout)
	go manager.captureOutput(screen, stderr)

	exited := make(chan struct{})
	go manager.waitForExit(screen, command, exited)

	return command, exited, nil
}

// waitForExit runs in its own goroutine. It takes manager.mutex only after Wait returns.
func (manager *Manager) waitForExit(screen string, command *exec.Cmd, exited chan<- struct{}) {
	if err := command.Wait(); err != nil {
		logger.Printf("Wallpaper process for %s exited with error: %v", screen, err)
	}
	manager.mutex.Lock()
	if active, exists := manager.activeWallpapers[screen]; exists && active.Cmd == command {
		delete(manager.activeWallpapers, screen)
	}
	manager.mutex.Unlock()
	close(exited)
}

func (manager *Manager) captureOutput(screen string, readCloser io.ReadCloser) {
	scanner := bufio.NewScanner(readCloser)
	for scanner.Scan() {
		message := scanner.Text()
		if message != "" {
			logger.WallpaperLog(screen, message)
		}
	}
}

func (manager *Manager) KillAll() {
	manager.mutex.Lock()
	defer manager.mutex.Unlock()
	for screen := range manager.activeWallpapers {
		manager.killWallpaperInternal(screen)
	}
	if _, err := StopEngines(); err != nil {
		logger.Printf("killall linux-wallpaperengine failed: %v", err)
	}
}

func (manager *Manager) UpdatePreview(execPath string, args []string, fullCommand string) {
	manager.mutex.Lock()
	defer manager.mutex.Unlock()

	if _, exists := manager.activeWallpapers[previewScreen]; exists {
		manager.killWallpaperInternal(previewScreen)
	}

	logger.Printf("Starting preview window... (%s %v)", execPath, args)
	manager.spawnWallpaper(DesiredWallpaper{Screen: previewScreen, Exec: execPath, Args: args, Command: fullCommand})
}

func (manager *Manager) StopPreview() {
	manager.mutex.Lock()
	defer manager.mutex.Unlock()

	if _, exists := manager.activeWallpapers[previewScreen]; exists {
		manager.killWallpaperInternal(previewScreen)
	}
}

func (manager *Manager) IsPreviewRunning() bool {
	manager.mutex.Lock()
	defer manager.mutex.Unlock()

	_, exists := manager.activeWallpapers[previewScreen]
	return exists
}
