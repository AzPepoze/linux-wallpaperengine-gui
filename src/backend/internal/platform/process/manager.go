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

// defaultStopTimeout is how long a stopped engine gets to exit after SIGTERM before SIGKILL.
const defaultStopTimeout = 3 * time.Second

const previewScreen = "__PREVIEW__"

// stopEngines is a variable so tests can replace the real killall call.
var stopEngines = StopEngines

type ActiveWallpaper struct {
	Cmd     *exec.Cmd
	Desired DesiredWallpaper
	// SupportsHandoff is true when the process was started while live handoff was on.
	SupportsHandoff bool
	// Paused is true after SetPaused(true) and stays with the process across a live handoff.
	Paused bool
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

// startPlan is what a start waits for and what can cancel it; it is captured under manager.mutex with the stops it follows.
type startPlan struct {
	desired       []DesiredWallpaper
	stopping      []*ActiveWallpaper
	generations   map[string]uint64
	killAllCount  uint64
	killAllSignal <-chan struct{}
}

type Manager struct {
	activeWallpapers map[string]*ActiveWallpaper
	// candidates are handoff candidates still inside their window, by screen.
	candidates map[string][]*ActiveWallpaper
	// stopping are engines told to stop that have not exited yet, by screen.
	stopping map[string][]*ActiveWallpaper
	// stopGenerations rises on every stop of a screen, so a start that waited can see the stop.
	stopGenerations map[string]uint64
	killAllCount    uint64
	// killAllSignal is closed by KillAll so a waiting start stops waiting.
	killAllSignal chan struct{}
	mutex         sync.Mutex
	// updateMutex keeps starts apart, because mutex is released while a start waits.
	updateMutex          sync.Mutex
	controlSocketHandoff bool
	handoffTimeout       time.Duration
	stopTimeout          time.Duration
	// onChange is called in its own goroutine whenever AllPaused may have changed.
	onChange func()
}

func NewManager() *Manager {
	return &Manager{
		activeWallpapers: make(map[string]*ActiveWallpaper),
		candidates:       make(map[string][]*ActiveWallpaper),
		stopping:         make(map[string][]*ActiveWallpaper),
		stopGenerations:  make(map[string]uint64),
		killAllSignal:    make(chan struct{}),
		handoffTimeout:   handoffWindow,
		stopTimeout:      defaultStopTimeout,
	}
}

// OnChange sets the callback that runs whenever AllPaused may have changed. It runs in its own goroutine, never under manager.mutex.
func (manager *Manager) OnChange(callback func()) {
	manager.mutex.Lock()
	defer manager.mutex.Unlock()

	manager.onChange = callback
}

// notifyChanged starts the OnChange callback. The caller holds manager.mutex; the callback runs after it is released.
func (manager *Manager) notifyChanged() {
	if manager.onChange != nil {
		go manager.onChange()
	}
}

// SetPaused pauses or resumes every running wallpaper except the preview.
func (manager *Manager) SetPaused(paused bool) {
	manager.mutex.Lock()
	defer manager.mutex.Unlock()

	for screen, active := range manager.activeWallpapers {
		if screen != previewScreen {
			active.Paused = paused
		}
	}
	manager.notifyChanged()
}

// AllPaused is true when at least one wallpaper other than the preview runs and every one of them is paused.
func (manager *Manager) AllPaused() bool {
	manager.mutex.Lock()
	defer manager.mutex.Unlock()

	wallpaperCount := 0
	for screen, active := range manager.activeWallpapers {
		if screen == previewScreen {
			continue
		}
		wallpaperCount++
		if !active.Paused {
			return false
		}
	}
	return wallpaperCount > 0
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
	starts := manager.applyDesiredWallpapers(desiredWallpapers)
	plan := manager.planStart(starts)
	manager.mutex.Unlock()

	manager.runStart(plan)
}

// killRemovedScreens stops engines whose screen is no longer wanted; it does not wait for them.
func (manager *Manager) killRemovedScreens(desiredWallpapers []DesiredWallpaper) {
	desiredScreens := make(map[string]bool)
	for _, desiredWallpaper := range desiredWallpapers {
		desiredScreens[desiredWallpaper.Screen] = true
	}

	for screen := range manager.screensWithEngines() {
		if screen == previewScreen {
			continue
		}
		if !desiredScreens[screen] {
			manager.killWallpaperInternal(screen)
		}
	}
}

// screensWithEngines returns the screens that have a running engine or a handoff candidate.
func (manager *Manager) screensWithEngines() map[string]bool {
	screens := make(map[string]bool)
	for screen := range manager.activeWallpapers {
		screens[screen] = true
	}
	for screen := range manager.candidates {
		screens[screen] = true
	}
	return screens
}

// applyDesiredWallpapers keeps or hands off each wallpaper, stops the ones that must restart, and returns every wallpaper that must start.
func (manager *Manager) applyDesiredWallpapers(desiredWallpapers []DesiredWallpaper) []DesiredWallpaper {
	var starts []DesiredWallpaper
	for _, desiredWallpaper := range desiredWallpapers {
		screen := desiredWallpaper.Screen
		active, exists := manager.activeWallpapers[screen]
		if !exists {
			manager.killWallpaperInternal(screen)
			starts = append(starts, desiredWallpaper)
			continue
		}

		if active.Desired.Command == desiredWallpaper.Command {
			logger.Printf("Wallpaper for %s is already running.", screen)
			continue
		}

		if manager.controlSocketHandoff && active.SupportsHandoff && !needsRestart(active.Desired, desiredWallpaper) {
			logger.Printf("Handing off wallpaper for %s...", screen)
			if manager.handoffWallpaper(active, desiredWallpaper) {
				continue
			}
			logger.Printf("Handoff for %s could not start; falling back to restart", screen)
		}

		logger.Printf("Updating wallpaper for %s...", screen)
		manager.killWallpaperInternal(screen)
		starts = append(starts, desiredWallpaper)
	}
	return starts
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

// planStart records what the starts must wait for. The caller holds manager.mutex and has just made its stops.
func (manager *Manager) planStart(desired []DesiredWallpaper) startPlan {
	plan := startPlan{
		desired:       desired,
		generations:   make(map[string]uint64),
		killAllCount:  manager.killAllCount,
		killAllSignal: manager.killAllSignal,
	}
	for _, desiredWallpaper := range desired {
		screen := desiredWallpaper.Screen
		plan.generations[screen] = manager.stopGenerations[screen]
		plan.stopping = append(plan.stopping, manager.stopping[screen]...)
	}
	return plan
}

// runStart waits for the planned stops outside manager.mutex, then starts every screen that no stop reached.
func (manager *Manager) runStart(plan startPlan) {
	if len(plan.desired) == 0 {
		return
	}

	manager.waitForStopped(plan)

	manager.mutex.Lock()
	defer manager.mutex.Unlock()
	for _, desiredWallpaper := range plan.desired {
		if manager.stoppedDuring(plan, desiredWallpaper.Screen) {
			logger.Printf("Start for %s cancelled: the screen was stopped while the old engine closed", desiredWallpaper.Screen)
			continue
		}
		logger.Printf("Starting wallpaper for %s... (%s %v)", desiredWallpaper.Screen, desiredWallpaper.Exec, desiredWallpaper.Args)
		manager.spawnWallpaper(desiredWallpaper)
	}
}

// stoppedDuring reports whether KillAll or a stop of this screen ran after the plan was made.
func (manager *Manager) stoppedDuring(plan startPlan, screen string) bool {
	return manager.killAllCount != plan.killAllCount || manager.stopGenerations[screen] != plan.generations[screen]
}

// waitForStopped waits for every planned engine to exit within one shared stopTimeout, or until KillAll, then SIGKILLs the rest.
// It must be called without manager.mutex held, because each exit needs it.
func (manager *Manager) waitForStopped(plan startPlan) {
	deadline := make(chan struct{})
	timer := time.AfterFunc(manager.stopTimeout, func() { close(deadline) })
	defer timer.Stop()

	for _, engine := range plan.stopping {
		select {
		case <-engine.exited:
		case <-deadline:
		case <-plan.killAllSignal:
		}
	}

	for _, engine := range plan.stopping {
		if hasExited(engine.exited) {
			continue
		}
		logger.Printf("Engine did not exit in time; killing it")
		signalProcessGroup(engine.Cmd, syscall.SIGKILL)
		<-engine.exited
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
	command, exited, err := manager.spawnProcess(desired.Screen, desired.Exec, desired.Args)
	if err != nil {
		logger.Printf("Failed to spawn handoff candidate for %s: %v", desired.Screen, err)
		return false
	}

	candidate := &ActiveWallpaper{Cmd: command, Desired: desired, SupportsHandoff: true, exited: exited}
	manager.candidates[desired.Screen] = append(manager.candidates[desired.Screen], candidate)
	go manager.watchHandoffCandidate(owner, candidate)
	return true
}

// watchHandoffCandidate resolves the handoff without blocking: a quick exit means
// the crossfade ran, outliving the window means the candidate is the new owner.
func (manager *Manager) watchHandoffCandidate(owner *ActiveWallpaper, candidate *ActiveWallpaper) {
	select {
	case <-candidate.exited:
		screen := candidate.Desired.Screen
		manager.mutex.Lock()
		if current, exists := manager.activeWallpapers[screen]; exists && current == owner {
			current.Desired = candidate.Desired
		}
		manager.mutex.Unlock()
		logger.Printf("Wallpaper handoff succeeded for %s", screen)

	case <-time.After(manager.handoffTimeout):
		manager.promoteCandidate(owner, candidate)
	}
}

// promoteCandidate makes a candidate that outlived its window the owner, unless a stop already took it.
func (manager *Manager) promoteCandidate(owner *ActiveWallpaper, candidate *ActiveWallpaper) {
	screen := candidate.Desired.Screen
	manager.mutex.Lock()
	defer manager.mutex.Unlock()

	if !listsProcess(manager.candidates[screen], candidate.Cmd) {
		logger.Printf("Handoff candidate for %s was stopped; not promoting it", screen)
		return
	}
	removeProcess(manager.candidates, screen, candidate.Cmd)

	if current, exists := manager.activeWallpapers[screen]; exists && current != owner {
		// Owner changed mid-handoff; this candidate is stale.
		manager.addStopping(screen, candidate)
		terminateProcess(candidate.Cmd)
		logger.Printf("Discarded stale handoff candidate for %s", screen)
		return
	}

	manager.activeWallpapers[screen] = candidate
	manager.notifyChanged()
	logger.Printf("Handoff candidate for %s is still running; promoted it to owner", screen)
}

// killWallpaperInternal sends SIGTERM to the screen's engine and handoff candidates and moves them to stopping. It does not wait.
func (manager *Manager) killWallpaperInternal(screen string) {
	manager.stopGenerations[screen]++
	active, exists := manager.activeWallpapers[screen]
	candidates := manager.candidates[screen]
	if !exists && len(candidates) == 0 {
		return
	}

	logger.Printf("Killing wallpaper for %s", screen)
	if exists {
		terminateProcess(active.Cmd)
		delete(manager.activeWallpapers, screen)
		manager.addStopping(screen, active)
		manager.notifyChanged()
	}
	for _, candidate := range candidates {
		terminateProcess(candidate.Cmd)
		manager.addStopping(screen, candidate)
	}
	delete(manager.candidates, screen)
}

func (manager *Manager) addStopping(screen string, engine *ActiveWallpaper) {
	manager.stopping[screen] = append(manager.stopping[screen], engine)
}

// forgetProcess drops an exited engine from every list it may be in. The caller holds manager.mutex.
func (manager *Manager) forgetProcess(screen string, command *exec.Cmd) {
	if active, exists := manager.activeWallpapers[screen]; exists && active.Cmd == command {
		delete(manager.activeWallpapers, screen)
	}
	removeProcess(manager.candidates, screen, command)
	removeProcess(manager.stopping, screen, command)
	manager.notifyChanged()
}

func removeProcess(lists map[string][]*ActiveWallpaper, screen string, command *exec.Cmd) {
	var remaining []*ActiveWallpaper
	for _, engine := range lists[screen] {
		if engine.Cmd != command {
			remaining = append(remaining, engine)
		}
	}
	if len(remaining) == 0 {
		delete(lists, screen)
		return
	}
	lists[screen] = remaining
}

func listsProcess(engines []*ActiveWallpaper, command *exec.Cmd) bool {
	for _, engine := range engines {
		if engine.Cmd == command {
			return true
		}
	}
	return false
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
	manager.notifyChanged()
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
	manager.forgetProcess(screen, command)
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

// KillAll stops every engine without waiting; a start that is waiting gives up.
func (manager *Manager) KillAll() {
	manager.mutex.Lock()
	defer manager.mutex.Unlock()

	manager.killAllCount++
	close(manager.killAllSignal)
	manager.killAllSignal = make(chan struct{})
	for screen := range manager.screensWithEngines() {
		manager.killWallpaperInternal(screen)
	}
	if _, err := stopEngines(); err != nil {
		logger.Printf("killall linux-wallpaperengine failed: %v", err)
	}
}

func (manager *Manager) UpdatePreview(execPath string, args []string, fullCommand string) {
	manager.updateMutex.Lock()
	defer manager.updateMutex.Unlock()

	manager.mutex.Lock()
	manager.killWallpaperInternal(previewScreen)
	plan := manager.planStart([]DesiredWallpaper{{Screen: previewScreen, Exec: execPath, Args: args, Command: fullCommand}})
	manager.mutex.Unlock()

	logger.Printf("Starting preview window... (%s %v)", execPath, args)
	manager.runStart(plan)
}

// StopPreview stops the preview without waiting; a preview start that is waiting gives up.
func (manager *Manager) StopPreview() {
	manager.mutex.Lock()
	defer manager.mutex.Unlock()

	manager.killWallpaperInternal(previewScreen)
}

func (manager *Manager) IsPreviewRunning() bool {
	manager.mutex.Lock()
	defer manager.mutex.Unlock()

	_, exists := manager.activeWallpapers[previewScreen]
	return exists
}
