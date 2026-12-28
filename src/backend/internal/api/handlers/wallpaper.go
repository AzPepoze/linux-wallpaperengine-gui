package handlers

import (
	"encoding/json"

	"linux-wallpaperengine-gui/src/backend/internal/api/models"
	"linux-wallpaperengine-gui/src/backend/internal/config"
	"linux-wallpaperengine-gui/src/backend/internal/core/wallpaper"
	"linux-wallpaperengine-gui/src/backend/internal/logger"
	"linux-wallpaperengine-gui/src/backend/internal/platform/engine"
)

func (handler *Handler) HandleWallpaper(request models.Request) models.Response {
	var response models.Response
	response.ID = request.ID

	switch request.Method {
	case "apply-wallpapers":
		if err := handler.wallpaperService.ApplyWallpapers(); err != nil {
			response.Error = err.Error()
		} else {
			response.Result = map[string]bool{"success": true}
		}
	case "load-wallpapers":
		metadata, err := handler.wallpaperService.LoadWallpapers()
		if err != nil {
			response.Error = err.Error()
			return response
		}
		streamID := handler.wallpaperService.NextStreamID()
		response.Result = map[string]interface{}{
			"success":                  true,
			"wallpapers":               map[string]interface{}{},
			"streamId":                 streamID,
			"selectedWallpaper":        metadata["selectedWallpaper"],
			"workshopPathValid":        metadata["workshopPathValid"],
			"wallpaperEnginePathValid": metadata["wallpaperEnginePathValid"],
		}
		response.AfterSend = func(encoder *models.SyncEncoder) {
			handler.streamWallpapers(encoder, streamID)
		}
	case "get-wallpaper-details":
		var parameters struct {
			ID string `json:"id"`
		}
		if err := json.Unmarshal(request.Params, &parameters); err != nil {
			response.Error = err.Error()
		} else {
			projectData, err := wallpaper.GetWallpaperDetails(parameters.ID)
			if err != nil {
				response.Error = err.Error()
			} else {
				response.Result = map[string]interface{}{"projectData": projectData}
			}
		}
	case "get-wallpaper-project-data":
		var parameters struct {
			ID string `json:"id"`
		}
		if err := json.Unmarshal(request.Params, &parameters); err != nil {
			response.Error = err.Error()
		} else {
			properties, err := wallpaper.GetWallpaperProjectData(parameters.ID)
			if err != nil {
				response.Error = err.Error()
			} else {
				response.Result = map[string]interface{}{"success": true, "properties": properties}
			}
		}
	case "get-wallpaper-size":
		var parameters struct {
			ID string `json:"id"`
		}
		if err := json.Unmarshal(request.Params, &parameters); err != nil {
			response.Error = err.Error()
		} else {
			size, err := wallpaper.FolderSize(parameters.ID)
			if err != nil {
				response.Error = err.Error()
			} else {
				response.Result = map[string]interface{}{"success": true, "size": size}
			}
		}
	case "get-wallpaper-base-path":
		if err := config.EnsureInitialized(); err != nil {
			response.Error = err.Error()
		} else {
			workshopPath, _ := config.ResolvedPaths()
			response.Result = workshopPath
		}
	case "get-builtin-wallpaper-base-path":
		if err := config.EnsureInitialized(); err != nil {
			response.Error = err.Error()
		} else {
			response.Result = wallpaper.BuiltInWallpaperDir()
		}
	case "get-assets-base-path":
		if err := config.EnsureInitialized(); err != nil {
			response.Error = err.Error()
		} else {
			_, wallpaperEnginePath := config.ResolvedPaths()
			response.Result = wallpaperEnginePath
		}
	case "get-engine-info":
		appConfig, err := config.ReadConfig()
		if err != nil {
			response.Error = err.Error()
		} else {
			identity := engine.Identify(appConfig.CustomExecutableLocation)
			response.Result = map[string]string{"implementation": identity.Implementation, "path": identity.Path}
		}
	case "get-engine-options":
		appConfig, err := config.ReadConfig()
		if err != nil {
			response.Error = err.Error()
		} else {
			list := engine.Options(engine.ResolveExecutable(appConfig.CustomExecutableLocation))
			response.Result = map[string]interface{}{"success": true, "groups": list.Groups, "settings": list.Settings}
		}
	case "kill-all-wallpapers":
		handler.wallpaperService.KillAllWallpapers()
		response.Result = map[string]bool{"success": true}
	case "kill-wallpaper":
		var parameters struct {
			FolderName string `json:"folderName"`
		}
		if err := json.Unmarshal(request.Params, &parameters); err != nil {
			response.Error = err.Error()
		} else {
			handler.wallpaperService.KillWallpaperByFolderName(parameters.FolderName)
			response.Result = map[string]bool{"success": true}
		}
	case "start-preview":
		var parameters struct {
			WallpaperID string `json:"wallpaperId"`
			Geometry    string `json:"geometry"`
		}
		if err := json.Unmarshal(request.Params, &parameters); err != nil {
			response.Error = err.Error()
		} else {
			if err := handler.wallpaperService.StartPreview(parameters.WallpaperID, parameters.Geometry); err != nil {
				response.Error = err.Error()
			} else {
				response.Result = map[string]bool{"success": true}
			}
		}
	case "stop-preview":
		if err := handler.wallpaperService.StopPreview(); err != nil {
			response.Error = err.Error()
		} else {
			response.Result = map[string]bool{"success": true}
		}
	case "is-preview-running":
		running := handler.wallpaperService.IsPreviewRunning()
		response.Result = map[string]bool{"running": running}
	}

	return response
}

// wallpaperBatch is the payload of one wallpapers-batch event.
type wallpaperBatch struct {
	StreamID   int64                                  `json:"streamId"`
	Wallpapers map[string]wallpaper.WallpaperListItem `json:"wallpapers"`
	Done       bool                                   `json:"done"`
	Error      string                                 `json:"error,omitempty"`
}

// streamWallpapers sends the scan to one connection as wallpapers-batch events, ending with a done event.
func (handler *Handler) streamWallpapers(encoder *models.SyncEncoder, streamID int64) {
	send := func(batch wallpaperBatch) error {
		return encoder.Encode(models.Event{Method: "wallpapers-batch", Params: batch})
	}
	scanErr := handler.wallpaperService.StreamWallpapers(func(batch map[string]wallpaper.WallpaperData) error {
		return send(wallpaperBatch{StreamID: streamID, Wallpapers: wallpaper.ListItems(batch)})
	})
	done := wallpaperBatch{StreamID: streamID, Wallpapers: wallpaper.ListItems(nil), Done: true}
	if scanErr != nil {
		done.Error = scanErr.Error()
		logger.Printf("Failed to stream wallpapers: %v", scanErr)
	}
	if err := send(done); err != nil {
		logger.Println("Encode error during wallpaper stream:", err)
	}
}
