package handlers

import (
	"fmt"

	"linux-wallpaperengine-gui/src/backend/internal/api/models"
	"linux-wallpaperengine-gui/src/backend/internal/core/playlist"
	"linux-wallpaperengine-gui/src/backend/internal/core/settings"
	"linux-wallpaperengine-gui/src/backend/internal/core/wallpaper"
	"linux-wallpaperengine-gui/src/backend/internal/platform/requirements"
)

type Handler struct {
	wallpaperService *wallpaper.Service
	playlistService  *playlist.Service
	settings         *settings.Service
	startupProblems  []requirements.Problem
	cleanupFunc      func()
}

func NewHandler(
	wallpaperService *wallpaper.Service,
	playlistService *playlist.Service,
	settingsService *settings.Service,
	startupProblems []requirements.Problem,
	cleanupFunc func(),
) *Handler {
	return &Handler{
		wallpaperService: wallpaperService,
		playlistService:  playlistService,
		settings:         settingsService,
		startupProblems:  startupProblems,
		cleanupFunc:      cleanupFunc,
	}
}

func (handler *Handler) HandleIPC(request models.Request, encoder *models.SyncEncoder) models.Response {
	switch request.Method {
	case "ping", "quit", "open-ui", "restart-ui", "set-language", "get-startup-problems":
		return handler.HandleSystem(request, encoder)

	case "get-config", "write-config", "open-config-editor", "toggle-autostart":
		return handler.HandleConfig(request)

	case "update-config", "set-wallpaper", "toggle-clone-mode", "toggle-span-mode", "clear-all-wallpapers",
		"save-wallpaper-property", "reset-wallpaper-property", "reset-wallpaper-properties":
		return handler.HandleSettings(request)

	case "get-screens":
		return handler.HandleDisplay(request)

	case "apply-wallpapers", "load-wallpapers", "get-wallpaper-project-data", "get-wallpaper-size",
		"get-wallpaper-base-path", "get-builtin-wallpaper-base-path", "get-assets-base-path", "kill-all-wallpapers", "kill-wallpaper",
		"start-preview", "stop-preview", "is-preview-running":
		return handler.HandleWallpaper(request)

	case "get-playlists", "create-playlist", "rename-playlist", "delete-playlist",
		"update-playlist-wallpapers", "start-playlist", "stop-playlist",
		"update-playlist-interval", "get-playlist-status":
		return handler.HandlePlaylist(request)

	case "get-installed-filters", "save-installed-filters", "get-workshop-filters", "save-workshop-filters":
		return handler.HandleFilter(request)

	default:
		return models.Response{
			ID:    request.ID,
			Error: fmt.Sprintf("unknown method: %s", request.Method),
		}
	}
}
