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

type playbackManager interface {
	AllPaused() bool
	SetPaused(paused bool)
	OnChange(callback func())
}

type menuEntry interface {
	SetTitle(title string)
	Show()
	Hide()
}

type pauseItem struct {
	entry           menuEntry
	manager         playbackManager
	executable      func() string
	running         atomic.Bool
	visibilityMutex sync.Mutex
}

// ============================
// Helpers
// ============================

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

// Read and set under one lock: an older change must not overwrite a newer label.
func (item *pauseItem) refreshLabel() {
	menuMutex.Lock()
	defer menuMutex.Unlock()
	item.setLabel()
}

func (item *pauseItem) setLabel() {
	key := "pauseWallpaper"
	if item.manager.AllPaused() {
		key = "resumeWallpaper"
	}
	item.entry.SetTitle(menuText(key))
}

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

func RegisterPlayback(manager playbackManager) {
	playback = manager
}

func RefreshPauseVisibility() {
	menuMutex.Lock()
	item := pause
	menuMutex.Unlock()
	if item != nil {
		item.refreshVisibility()
	}
}
