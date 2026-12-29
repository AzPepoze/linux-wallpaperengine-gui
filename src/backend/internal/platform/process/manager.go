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

const defaultStopTimeout = 3 * time.Second

const previewScreen = "__PREVIEW__"

var stopEngines = StopEngines

type ActiveWallpaper struct {
	Cmd     *exec.Cmd
	Desired DesiredWallpaper
	// SupportsHandoff is true when the process was started while live handoff was on.
	SupportsHandoff bool
	Paused          bool
	exited          <-chan struct{}
}

type DesiredWallpaper struct {
	Screen  string
	Exec    string
	Args    []string
	Command string

	Wallpaper        string
	RestartKey       string
	SameWallpaperKey string
	PropertyNames    []string
}

type startPlan struct {
	desired       []DesiredWallpaper
	stopping      []*ActiveWallpaper
	generations   map[string]uint64
	killAllCount  uint64
	killAllSignal <-chan struct{}
}

type Manager struct {
	activeWallpapers map[string]*ActiveWallpaper
	candidates       map[string][]*ActiveWallpaper
	stopping         map[string][]*ActiveWallpaper
	stopGenerations  map[string]uint64
	killAllCount     uint64
	killAllSignal    chan struct{}
	mutex            sync.Mutex
	// updateMutex keeps starts apart, because mutex is released while a start waits.
	updateMutex          sync.Mutex
	controlSocketHandoff bool
	handoffTimeout       time.Duration
	stopTimeout          time.Duration
	onChange             func()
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

// The callback runs in its own goroutine, never under manager.mutex.
func (manager *Manager) OnChange(callback func()) {
	manager.mutex.Lock()
	defer manager.mutex.Unlock()

	manager.onChange = callback
}

// The callback runs after manager.mutex is released.
func (manager *Manager) notifyChanged() {
	if manager.onChange != nil {
		go manager.onChange()
	}
}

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

func (manager *Manager) stoppedDuring(plan startPlan, screen string) bool {
	return manager.killAllCount != plan.killAllCount || manager.stopGenerations[screen] != plan.generations[screen]
}

// Called without manager.mutex: each exit needs it to finish.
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
