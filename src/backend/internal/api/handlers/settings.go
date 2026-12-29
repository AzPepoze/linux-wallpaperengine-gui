package handlers

import (
	"encoding/json"

	"linux-wallpaperengine-gui/src/backend/internal/api/models"
	"linux-wallpaperengine-gui/src/backend/internal/core/settings"
	"linux-wallpaperengine-gui/src/backend/internal/ui/tray"
)

// ============================
// Config
// ============================

var updateTrayTitle = tray.UpdateTitle

// ============================
// Types
// ============================

type setWallpaperParams struct {
	ID     *string `json:"id"`
	Screen string  `json:"screen"`
}

type toggleModeParams struct {
	Enabled         bool            `json:"enabled"`
	GlobalWallpaper json.RawMessage `json:"globalWallpaper"`
}

type wallpaperPropertyParams struct {
	ID    string `json:"id"`
	Key   string `json:"key"`
	Value string `json:"value"`
}

type resetPropertyParams struct {
	ID  string `json:"id"`
	Key string `json:"key"`
}

type resetPropertiesParams struct {
	ID string `json:"id"`
}

// ============================
// Helpers
// ============================

// parseOptionalString keeps "absent" apart from "null", which the toggles treat differently.
func parseOptionalString(raw json.RawMessage) (settings.OptionalString, error) {
	if len(raw) == 0 {
		return settings.OptionalString{}, nil
	}
	var value *string
	if err := json.Unmarshal(raw, &value); err != nil {
		return settings.OptionalString{}, err
	}
	return settings.OptionalString{Set: true, Value: value}, nil
}

func successResponse(id int, err error) models.Response {
	response := models.Response{ID: id}
	if err != nil {
		response.Error = err.Error()
		return response
	}
	response.Result = map[string]bool{"success": true}
	return response
}

// ============================
// Main logic
// ============================

// HandleSettings serves the wallpaper and config writes that the Electron UI used to do itself.
func (handler *Handler) HandleSettings(request models.Request) models.Response {
	var err error
	switch request.Method {
	case "set-wallpaper":
		err = handler.setWallpaper(request.Params)
	case "toggle-clone-mode":
		err = handler.toggleMode(request.Params, handler.settings.ToggleCloneMode)
	case "toggle-span-mode":
		err = handler.toggleMode(request.Params, handler.settings.ToggleSpanMode)
	case "clear-all-wallpapers":
		err = handler.settings.ClearAllWallpapers()
	case "save-wallpaper-property":
		err = handler.saveWallpaperProperty(request.Params)
	case "reset-wallpaper-property":
		err = handler.resetWallpaperProperty(request.Params)
	case "reset-wallpaper-properties":
		err = handler.resetWallpaperProperties(request.Params)
	case "update-config":
		err = handler.updateConfig(request.Params)
	}
	return successResponse(request.ID, err)
}

func (handler *Handler) setWallpaper(raw json.RawMessage) error {
	var params setWallpaperParams
	if err := json.Unmarshal(raw, &params); err != nil {
		return err
	}
	return handler.settings.SetWallpaper(params.ID, params.Screen)
}

func (handler *Handler) toggleMode(raw json.RawMessage, toggle func(bool, settings.OptionalString) error) error {
	var params toggleModeParams
	if err := json.Unmarshal(raw, &params); err != nil {
		return err
	}
	globalWallpaper, err := parseOptionalString(params.GlobalWallpaper)
	if err != nil {
		return err
	}
	return toggle(params.Enabled, globalWallpaper)
}

func (handler *Handler) saveWallpaperProperty(raw json.RawMessage) error {
	var params wallpaperPropertyParams
	if err := json.Unmarshal(raw, &params); err != nil {
		return err
	}
	return handler.settings.SaveWallpaperProperty(params.ID, params.Key, params.Value)
}

func (handler *Handler) resetWallpaperProperty(raw json.RawMessage) error {
	var params resetPropertyParams
	if err := json.Unmarshal(raw, &params); err != nil {
		return err
	}
	return handler.settings.ResetWallpaperProperty(params.ID, params.Key)
}

func (handler *Handler) resetWallpaperProperties(raw json.RawMessage) error {
	var params resetPropertiesParams
	if err := json.Unmarshal(raw, &params); err != nil {
		return err
	}
	return handler.settings.ResetWallpaperProperties(params.ID)
}

func (handler *Handler) updateConfig(raw json.RawMessage) error {
	var patch map[string]any
	if err := json.Unmarshal(raw, &patch); err != nil {
		return err
	}
	conf, err := handler.settings.UpdateConfig(patch)
	if err != nil {
		return err
	}
	updateTrayTitle(conf.HideTrayLabel)
	tray.RefreshPauseVisibility()
	return nil
}
