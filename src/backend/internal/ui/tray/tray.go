package tray

import (
	"fmt"
	"os"
	"path/filepath"
	"sync"

	"linux-wallpaperengine-gui/src/backend/internal/config"
	"linux-wallpaperengine-gui/src/backend/internal/i18n"
	"linux-wallpaperengine-gui/src/backend/internal/logger"

	"github.com/getlantern/systray"
)

var (
	onShow             func()
	onClose            func()
	onRestartWallpaper func()
	onQuit             func()

	playback playbackManager

	// menuMutex guards pause, menuLanguage and the menu texts, which change from several goroutines.
	menuMutex    sync.Mutex
	pause        *pauseItem
	menuLanguage string
	menuShow     *systray.MenuItem
	menuClose    *systray.MenuItem
	menuRestart  *systray.MenuItem
	menuPause    *systray.MenuItem
	menuQuit     *systray.MenuItem
)

func RegisterCallbacks(show func(), close func(), restart func(), quit func()) {
	onShow = show
	onClose = close
	onRestartWallpaper = restart
	onQuit = quit
}

func Run() {
	systray.Run(onReady, onExit)
}

func onReady() {
	// Try to find the icon
	executable, _ := os.Executable()
	appDir := filepath.Dir(executable)
	cwd, _ := os.Getwd()

	// Potential icon paths in order of priority
	iconPaths := []string{
		filepath.Join(cwd, "packaging", "shared", "assets", "io.github.AzPepoze.linux-wallpaperengine-gui.png"), // dev
		filepath.Join(appDir, "icon.png"), // next to binary
		"/usr/share/icons/hicolor/512x512/apps/io.github.AzPepoze.linux-wallpaperengine-gui.png",
	}

	var iconData []byte
	var foundPath string
	for _, p := range iconPaths {
		data, err := os.ReadFile(p)
		if err == nil {
			iconData = data
			foundPath = p
			break
		}
	}

	if iconData != nil {
		fmt.Printf("[BACKEND] Found tray icon at: %s (%d bytes)\n", foundPath, len(iconData))
		systray.SetIcon(iconData)
	} else {
		fmt.Printf("[BACKEND] ERROR: Tray icon not found. Searched in: %v\n", iconPaths)
	}

	// Optionally hide the tray label per user config
	appConfig, err := config.ReadConfig()
	if err == nil && appConfig.HideTrayLabel {
		systray.SetTitle("")
		systray.SetTooltip("")
	} else {
		systray.SetTooltip("Linux Wallpaper Engine GUI")
		systray.SetTitle("Linux Wallpaper Engine GUI")
	}

	language := i18n.Resolve(appConfig.Language)
	menuMutex.Lock()
	menuLanguage = language
	menuMutex.Unlock()

	menuShow = systray.AddMenuItem("", "")
	menuClose = systray.AddMenuItem("", "")
	menuPause = systray.AddMenuItem("", "")
	menuRestart = systray.AddMenuItem("", "")
	systray.AddSeparator()
	menuQuit = systray.AddMenuItem("", "")
	setupPause()
	relabel()

	go func() {
		for {
			select {
			case <-menuShow.ClickedCh:
				if onShow != nil {
					onShow()
				}
			case <-menuClose.ClickedCh:
				if onClose != nil {
					onClose()
				}
			case <-menuRestart.ClickedCh:
				if onRestartWallpaper != nil {
					onRestartWallpaper()
				}
			case <-menuPause.ClickedCh:
				go pause.toggle()
			case <-menuQuit.ClickedCh:
				if onQuit != nil {
					onQuit()
				}
			}
		}
	}()
}

func onExit() {
	// Cleanup if needed
}

// SetLanguage relabels the tray menu in place. Unknown codes are ignored.
func SetLanguage(language string) {
	if !i18n.Available(language) {
		logger.Printf("Ignoring unknown tray language: %q", language)
		return
	}
	menuMutex.Lock()
	menuLanguage = language
	menuMutex.Unlock()
	relabel()
}

// menuText needs menuMutex held.
func menuText(key string) string {
	return i18n.T(menuLanguage, "tray.menu."+key)
}

func relabel() {
	menuMutex.Lock()
	defer menuMutex.Unlock()

	menuShow.SetTitle(menuText("show"))
	menuShow.SetTooltip(menuText("showTooltip"))
	menuClose.SetTitle(menuText("hide"))
	menuClose.SetTooltip(menuText("hideTooltip"))
	menuRestart.SetTitle(menuText("restartWallpaper"))
	menuRestart.SetTooltip(menuText("restartWallpaperTooltip"))
	pause.setLabel()
	menuQuit.SetTitle(menuText("quit"))
	menuQuit.SetTooltip(menuText("quitTooltip"))
}

// setupPause creates the pause item state, keeps its label in step with the manager and checks its visibility.
func setupPause() {
	item := &pauseItem{entry: menuPause, manager: playback, executable: currentExecutable}
	menuMutex.Lock()
	pause = item
	menuMutex.Unlock()
	playback.OnChange(item.refreshLabel)
	item.refreshVisibility()
}

// UpdateTitle sets or hides the tray label at runtime (no restart needed).
func UpdateTitle(hide bool) {
	if hide {
		systray.SetTitle("")
		systray.SetTooltip("")
	} else {
		systray.SetTooltip("Linux Wallpaper Engine GUI")
		systray.SetTitle("Linux Wallpaper Engine GUI")
	}
}

func Quit() {
	systray.Quit()
}
