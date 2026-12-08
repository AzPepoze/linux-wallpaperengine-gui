package settings

import (
	"encoding/json"
	"errors"
	"fmt"

	"linux-wallpaperengine-gui/src/backend/internal/config"
	"linux-wallpaperengine-gui/src/backend/internal/platform/display"
)

// ============================
// Config
// ============================

// DefaultDeps uses the real config file, xrandr and the given apply function.
func DefaultDeps(apply func() error) Deps {
	return Deps{
		Read:    config.ReadConfig,
		Write:   config.WriteConfig,
		Screens: display.GetScreens,
		Apply:   apply,
	}
}

func NewService(deps Deps) *Service {
	return &Service{deps: deps}
}

// ============================
// Types
// ============================

// Deps holds every outside effect the service uses, so tests can replace them.
type Deps struct {
	Read    func() (config.AppConfig, error)
	Write   func(config.AppConfig) error
	Screens func() ([]string, error)
	Apply   func() error
}

// OptionalString tells "field absent" apart from "field set to null".
type OptionalString struct {
	Set   bool
	Value *string
}

type Service struct {
	deps Deps
}

// ============================
// Helpers
// ============================

func (service *Service) mutate(change func(*config.AppConfig) error) (config.AppConfig, error) {
	conf, err := service.deps.Read()
	if err != nil {
		return conf, err
	}
	if err := change(&conf); err != nil {
		return conf, err
	}
	if err := service.deps.Write(conf); err != nil {
		return conf, err
	}
	return conf, nil
}

func setScreenWallpaper(conf *config.AppConfig, screenName string, wallpaperID *string) {
	for index := range conf.Screens {
		if conf.Screens[index].Name == screenName {
			conf.Screens[index].Wallpaper = wallpaperID
			return
		}
	}
	conf.Screens = append(conf.Screens, config.ScreenConfig{Name: screenName, Wallpaper: wallpaperID})
}

func applyGlobalWallpaper(conf *config.AppConfig, globalWallpaper OptionalString) {
	if globalWallpaper.Set {
		conf.GlobalWallpaper = globalWallpaper.Value
	}
}

func mergeConfig(current config.AppConfig, patch map[string]any) (config.AppConfig, error) {
	if patch == nil {
		return current, errors.New("update-config expects an object")
	}
	var base map[string]any
	encoded, err := json.Marshal(current)
	if err != nil {
		return current, err
	}
	if err := json.Unmarshal(encoded, &base); err != nil {
		return current, err
	}
	deepMerge(base, patch)

	merged, err := json.Marshal(base)
	if err != nil {
		return current, fmt.Errorf("merged config is invalid: %w", err)
	}
	var result config.AppConfig
	if err := json.Unmarshal(merged, &result); err != nil {
		return current, fmt.Errorf("merged config is invalid: %w", err)
	}
	return result, nil
}

func deepMerge(dst, src map[string]any) {
	for key, value := range src {
		srcMap, srcIsMap := value.(map[string]any)
		dstMap, dstIsMap := dst[key].(map[string]any)
		if srcIsMap && dstIsMap {
			deepMerge(dstMap, srcMap)
			continue
		}
		dst[key] = value
	}
}

// ============================
// Main logic
// ============================

// SetWallpaper sets the wallpaper of one screen, or of every connected screen when screen is empty.
func (service *Service) SetWallpaper(wallpaperID *string, screen string) error {
	screenNames := []string{screen}
	if screen == "" {
		available, err := service.deps.Screens()
		if err != nil {
			return err
		}
		screenNames = available
	}

	if _, err := service.mutate(func(conf *config.AppConfig) error {
		for _, name := range screenNames {
			setScreenWallpaper(conf, name, wallpaperID)
		}
		if conf.CloneMode || conf.SpanMode {
			conf.GlobalWallpaper = wallpaperID
		}
		return nil
	}); err != nil {
		return err
	}
	return service.deps.Apply()
}

// ToggleCloneMode turns clone mode on or off. Turning it on also turns span mode off.
func (service *Service) ToggleCloneMode(enabled bool, globalWallpaper OptionalString) error {
	if _, err := service.mutate(func(conf *config.AppConfig) error {
		conf.CloneMode = enabled
		if enabled {
			conf.SpanMode = false
		}
		applyGlobalWallpaper(conf, globalWallpaper)
		return nil
	}); err != nil {
		return err
	}
	return service.deps.Apply()
}

// ToggleSpanMode turns span mode on or off. Turning it on also turns clone mode off.
func (service *Service) ToggleSpanMode(enabled bool, globalWallpaper OptionalString) error {
	if _, err := service.mutate(func(conf *config.AppConfig) error {
		conf.SpanMode = enabled
		if enabled {
			conf.CloneMode = false
		}
		applyGlobalWallpaper(conf, globalWallpaper)
		return nil
	}); err != nil {
		return err
	}
	return service.deps.Apply()
}

// ClearAllWallpapers removes every screen assignment and applies the change.
func (service *Service) ClearAllWallpapers() error {
	if _, err := service.mutate(func(conf *config.AppConfig) error {
		conf.Screens = []config.ScreenConfig{}
		return nil
	}); err != nil {
		return err
	}
	return service.deps.Apply()
}

// SaveWallpaperProperty stores one property value for a wallpaper and applies it.
func (service *Service) SaveWallpaperProperty(id, key, value string) error {
	if _, err := service.mutate(func(conf *config.AppConfig) error {
		if conf.WallpaperProperties == nil {
			conf.WallpaperProperties = map[string]map[string]string{}
		}
		if conf.WallpaperProperties[id] == nil {
			conf.WallpaperProperties[id] = map[string]string{}
		}
		conf.WallpaperProperties[id][key] = value
		return nil
	}); err != nil {
		return err
	}
	return service.deps.Apply()
}

// ResetWallpaperProperty removes one stored property value and applies the change.
func (service *Service) ResetWallpaperProperty(id, key string) error {
	if _, err := service.mutate(func(conf *config.AppConfig) error {
		delete(conf.WallpaperProperties[id], key)
		return nil
	}); err != nil {
		return err
	}
	return service.deps.Apply()
}

// ResetWallpaperProperties removes all stored property values of a wallpaper and applies the change.
func (service *Service) ResetWallpaperProperties(id string) error {
	if _, err := service.mutate(func(conf *config.AppConfig) error {
		delete(conf.WallpaperProperties, id)
		return nil
	}); err != nil {
		return err
	}
	return service.deps.Apply()
}

// UpdateConfig deep-merges patch into the stored config and returns the result. It does not apply wallpapers.
func (service *Service) UpdateConfig(patch map[string]any) (config.AppConfig, error) {
	return service.mutate(func(conf *config.AppConfig) error {
		merged, err := mergeConfig(*conf, patch)
		if err != nil {
			return err
		}
		*conf = merged
		return nil
	})
}
