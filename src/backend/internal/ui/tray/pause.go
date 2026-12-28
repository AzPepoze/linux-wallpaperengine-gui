package tray

import (
	"sync"
	"sync/atomic"

	"linux-wallpaperengine-gui/src/backend/internal/config"
	"linux-wallpaperengine-gui/src/backend/internal/logger"
	"linux-wallpaperengine-gui/src/backend/internal/platform/engine"
)

// ============================
// Types
// ============================

// playbackManager is what the pause item needs from the process manager.
type playbackManager interface {
	AllPaused() bool
	SetPaused(paused bool)
	OnChange(callback func())
}

// menuEntry is the part of a systray menu item that the pause item changes.
type menuEntry interface {
	SetTitle(title string)
	Show()
	Hide()
}

// pauseItem pauses every wallpaper, or resumes them when all are paused.
type pauseItem struct {
	entry      menuEntry
	manager    playbackManager
	executable func() string
	// running is true while one engine call runs; clicks during a call are ignored.
	running atomic.Bool
	// visibilityMutex keeps the show/hide checks in config order.
	visibilityMutex sync.Mutex
}

// ============================
// Helpers
// ============================

// currentExecutable returns the engine path from the config, read on each use so a changed path is picked up.
func currentExecutable() string {
	appConfig, err := config.ReadConfig()
	if err != nil {
		logger.Printf("Failed to read config for the pause item: %v", err)
		return engine.ResolveExecutable("")
	}
	return engine.ResolveExecutable(appConfig.CustomExecutableLocation)
}

// ============================
// Main logic
// ============================

// toggle runs in its own goroutine. It pauses unless every wallpaper is already paused.
func (item *pauseItem) toggle() {
	if !item.running.CompareAndSwap(false, true) {
		return
	}
	defer item.running.Store(false)

	paused := !item.manager.AllPaused()
	if err := engine.SetPlayback(item.executable(), paused); err != nil {
		logger.Printf("Failed to change wallpaper playback: %v", err)
		return
	}
	item.manager.SetPaused(paused)
}

// refreshLabel reads the state and sets the text under one lock, so an older change can't overwrite a newer one.
func (item *pauseItem) refreshLabel() {
	menuMutex.Lock()
	defer menuMutex.Unlock()
	item.setLabel()
}

// setLabel shows "Resume Wallpaper" when every wallpaper is paused, otherwise "Pause Wallpaper". It needs menuMutex held.
func (item *pauseItem) setLabel() {
	key := "pauseWallpaper"
	if item.manager.AllPaused() {
		key = "resumeWallpaper"
	}
	item.entry.SetTitle(menuText(key))
}

// refreshVisibility shows the item only when the engine has --pause. Reading the engine options can take a while, so it runs in its own goroutine.
func (item *pauseItem) refreshVisibility() {
	go func() {
		item.visibilityMutex.Lock()
		defer item.visibilityMutex.Unlock()

		if engine.SupportsPlayback(item.executable()) {
			item.entry.Show()
			return
		}
		item.entry.Hide()
	}()
}

// RegisterPlayback gives the pause item the process manager. Call it before Run.
func RegisterPlayback(manager playbackManager) {
	playback = manager
}

// RefreshPauseVisibility re-checks whether the pause item is shown; call it after the config changes.
func RefreshPauseVisibility() {
	menuMutex.Lock()
	item := pause
	menuMutex.Unlock()
	if item != nil {
		item.refreshVisibility()
	}
}
