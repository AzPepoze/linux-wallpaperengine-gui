package app

import (
	"encoding/json"
	"fmt"
	"net"
	"os"
	"os/signal"
	"path/filepath"
	"syscall"

	"linux-wallpaperengine-gui/src/backend/internal/api"
	"linux-wallpaperengine-gui/src/backend/internal/api/handlers"
	"linux-wallpaperengine-gui/src/backend/internal/api/models"
	"linux-wallpaperengine-gui/src/backend/internal/config"
	"linux-wallpaperengine-gui/src/backend/internal/core/playlist"
	"linux-wallpaperengine-gui/src/backend/internal/core/settings"
	"linux-wallpaperengine-gui/src/backend/internal/core/wallpaper"
	"linux-wallpaperengine-gui/src/backend/internal/i18n"
	"linux-wallpaperengine-gui/src/backend/internal/logger"
	"linux-wallpaperengine-gui/src/backend/internal/platform/dialog"
	"linux-wallpaperengine-gui/src/backend/internal/platform/display"
	"linux-wallpaperengine-gui/src/backend/internal/platform/engine"
	"linux-wallpaperengine-gui/src/backend/internal/platform/fullscreen"
	"linux-wallpaperengine-gui/src/backend/internal/platform/notification"
	"linux-wallpaperengine-gui/src/backend/internal/platform/process"
	"linux-wallpaperengine-gui/src/backend/internal/platform/requirements"
	"linux-wallpaperengine-gui/src/backend/internal/ui/launcher"
	"linux-wallpaperengine-gui/src/backend/internal/ui/tray"
)

type App struct {
	socketPath       string
	options          Options
	processManager   *process.Manager
	wallpaperService *wallpaper.Service
	playlistService  *playlist.Service
	settingsService  *settings.Service
}

func NewApp(options Options) *App {
	processManager := process.NewManager()
	wallpaperService := wallpaper.NewService(processManager)
	playlistService := playlist.NewService(wallpaperService)
	settingsService := settings.NewService(settings.DefaultDeps(wallpaperService.ApplyWallpapers))

	return &App{
		socketPath:       filepath.Join(os.TempDir(), "linux-wallpaperengine-gui.sock"),
		options:          options,
		processManager:   processManager,
		wallpaperService: wallpaperService,
		playlistService:  playlistService,
		settingsService:  settingsService,
	}
}

func (application *App) Run() {
	if application.options.Quit {
		application.quitRunningInstance()
		return
	}

	// Detect and log Wayland session
	if launcher.IsWaylandSession() {
		logger.Println("⚠️  Wayland session detected")
	}

	// Handle single instance
	if application.handleSingleInstance() {
		return
	}

	// Ensure config is initialized
	if err := config.EnsureInitialized(); err != nil {
		logger.Printf("Failed to initialize config: %v", err)
	}

	// Detect which wallpaper engine binary is configured and log its identity
	if appConfig, err := config.ReadConfig(); err != nil {
		logger.Printf("Failed to read config during engine detection: %v", err)
	} else {
		engine.Detect(engine.ResolveExecutable(appConfig.CustomExecutableLocation))
	}
	application.checkStartupRequirements()

	// Start components
	application.setupDisplayWatcher()
	application.setupFullscreenDetector()
	application.applyInitialWallpapers()
	application.setupTray()
	application.handleSignals()

	// Start socket server
	apiHandler := handlers.NewHandler(
		application.wallpaperService,
		application.playlistService,
		application.settingsService,
		application.Cleanup,
	)
	go api.StartServer(application.socketPath, apiHandler)

	launcher.SetShowWindow(func() { api.BroadcastEvent("show-window", nil) })

	// Start UI if not minimized
	if !application.options.Minimized {
		go launcher.Start()
	} else {
		logger.Println("Starting in minimized mode")
	}

	// Run tray loop (blocking)
	tray.Run()
}

// checkStartupRequirements logs each missing or wrong requirement. It shows one
// system dialog listing them all only when the Qt window cannot start, since the
// window shows the problems itself otherwise. The dialog runs in a goroutine and
// never blocks startup.
func (application *App) checkStartupRequirements() {
	appConfig, err := config.ReadConfig()
	if err != nil {
		logger.Printf("Startup checks skipped, config unreadable: %v", err)
		return
	}
	input := requirements.Input{
		CustomExecutable: appConfig.CustomExecutableLocation,
		Workshop:         config.WorkshopPath,
		WallpaperEngine:  config.WallpaperEnginePath,
	}
	problems := requirements.NewChecker(requirements.DefaultDeps()).Check(input)
	for _, problem := range problems {
		logger.Printf("Startup check: %s", problem.Message)
		if problem.Hint != "" {
			logger.Printf("Startup check hint: %s", problem.Hint)
		}
	}
	blocker := launcher.StartBlocker()
	if blocker == "" {
		return
	}
	logger.Printf("Startup check: %s", blocker)
	if !hasQtProblem(problems) {
		windowProblem := requirements.Problem{Kind: requirements.KindQt, Message: blocker}
		problems = append([]requirements.Problem{windowProblem}, problems...)
	}
	language := i18n.Resolve(appConfig.Language)
	title := i18n.T(language, "tray.menu.problems")
	okLabel := i18n.T(language, "tray.menu.ok")
	go func() {
		if _, err := dialog.ShowProblems(problems, title, okLabel); err != nil {
			logger.Printf("Failed to show problems dialog: %v", err)
		}
	}()
}

func hasQtProblem(problems []requirements.Problem) bool {
	for _, problem := range problems {
		if problem.Kind == requirements.KindQt {
			return true
		}
	}
	return false
}

func (application *App) handleSingleInstance() bool {
	connection, err := net.Dial("unix", application.socketPath)
	if err == nil {
		if !application.options.Minimized {
			fmt.Println("Another instance is already running. Opening UI...")
			encoder := json.NewEncoder(connection)
			request := models.Request{
				ID:     999,
				Method: "open-ui",
			}
			if err := encoder.Encode(request); err != nil {
				fmt.Printf("Failed to notify running instance: %v\n", err)
			}
		}
		if err := connection.Close(); err != nil {
			fmt.Printf("Error closing connection: %v\n", err)
		}
		return true
	}
	return false
}

func (application *App) setupDisplayWatcher() {
	display.StartWatcher(func() {
		logger.Println("Displays changed, broadcasting and re-applying wallpapers...")
		if err := application.wallpaperService.ApplyWallpapers(); err != nil {
			logger.Printf("Failed to apply wallpapers on display change: %v", err)
			notification.Error("Wallpaper Engine Error", "Failed to apply wallpapers on display change: "+err.Error())
		}
		api.BroadcastEvent("screens-changed", nil)
	})
}

func (application *App) setupFullscreenDetector() {
	fullscreen.StartDetector(func(isFullscreen bool) {
		if isFullscreen {
			application.playlistService.PausePlaylistCycle()
		} else {
			application.playlistService.ResumePlaylistCycle()
		}
	})
}

func (application *App) applyInitialWallpapers() {
	go func() {
		if err := application.wallpaperService.ApplyWallpapers(); err != nil {
			logger.Printf("Failed to apply wallpapers on startup: %v", err)
			notification.Error("Wallpaper Engine Error", "Failed to apply wallpapers on startup: "+err.Error())
		}

		appConfig, err := config.ReadConfig()
		if err != nil {
			logger.Printf("Failed to read config: %v", err)
			notification.Error("Wallpaper Engine Error", "Failed to read config: "+err.Error())
			return
		}

		for _, screenName := range playlist.ScreensToResume(appConfig) {
			if err := application.playlistService.StartPlaylistCycle(screenName); err != nil {
				logger.Printf("Failed to start playlist cycle for screen %s: %v", screenName, err)
			}
		}
	}()
}

func (application *App) setupTray() {
	tray.RegisterPlayback(application.processManager)
	tray.RegisterCallbacks(
		func() { // Open callback
			go launcher.Open("")
		},
		func() { // Close callback
			if launcher.IsRunning() {
				logger.Println("Closing UI to tray...")
				launcher.Stop()
			}
		},
		func() { // Restart wallpaper callback
			logger.Println("Restarting wallpapers from tray...")
			application.wallpaperService.KillAllWallpapers()
			if err := application.wallpaperService.ApplyWallpapers(); err != nil {
				logger.Printf("Failed to apply wallpapers on restart: %v", err)
			}
		},
		func() { // Quit callback
			application.Cleanup()
			os.Exit(0)
		},
	)
}

func (application *App) handleSignals() {
	signalChannel := make(chan os.Signal, 1)
	signal.Notify(signalChannel, os.Interrupt, syscall.SIGTERM)
	go func() {
		<-signalChannel
		logger.Println("Received termination signal")
		application.Cleanup()
		os.Exit(0)
	}()
}

func (application *App) Cleanup() {
	logger.Println("Performing cleanup...")
	application.processManager.KillAll()
	fullscreen.StopDetector()
	launcher.Stop()
	if _, err := os.Stat(application.socketPath); err == nil {
		if err := os.Remove(application.socketPath); err != nil {
			logger.Printf("Error removing socket file during cleanup: %v", err)
		}
	}
	tray.Quit()
}
