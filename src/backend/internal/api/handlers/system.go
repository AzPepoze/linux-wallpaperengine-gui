package handlers

import (
	"encoding/json"
	"os"
	"time"

	"linux-wallpaperengine-gui/src/backend/internal/api/models"
	"linux-wallpaperengine-gui/src/backend/internal/logger"
	"linux-wallpaperengine-gui/src/backend/internal/platform/requirements"
	"linux-wallpaperengine-gui/src/backend/internal/ui/launcher"
	"linux-wallpaperengine-gui/src/backend/internal/ui/tray"
)

func (handler *Handler) HandleSystem(request models.Request, encoder *models.SyncEncoder) models.Response {
	var response models.Response
	response.ID = request.ID

	switch request.Method {
	case "ping":
		response.Result = "pong"
	case "quit":
		response.Result = "ok"
		if err := encoder.Encode(response); err != nil {
			logger.Println("Encode error during quit:", err)
		}
		time.Sleep(100 * time.Millisecond)
		handler.cleanupFunc()
		os.Exit(0)
	case "open-ui":
		if !launcher.IsRunning() {
			go launcher.Start()
			response.Result = map[string]string{"status": "starting"}
		} else {
			response.Result = map[string]string{"status": "already_running"}
		}
	case "get-startup-problems":
		problems := handler.startupProblems
		if problems == nil {
			problems = []requirements.Problem{}
		}
		response.Result = problems
	case "restart-ui":
		response.Result = "ok"
		if err := encoder.Encode(response); err != nil {
			logger.Println("Encode error during restart-ui:", err)
		}
		go func() {
			// Give the frontend time to exit gracefully, or kill it if it doesn't
			time.Sleep(500 * time.Millisecond)
			launcher.Stop()
			time.Sleep(500 * time.Millisecond)
			launcher.Start()
		}()
	case "set-language":
		var language string
		if err := json.Unmarshal(request.Params, &language); err != nil {
			response.Error = err.Error()
		} else {
			tray.SetLanguage(language)
			response.Result = map[string]bool{"success": true}
		}
	}

	return response
}
