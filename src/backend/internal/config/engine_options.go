package config

import (
	"encoding/json"
	"os"

	"linux-wallpaperengine-gui/src/backend/internal/logger"
)

// ============================
// Config
// ============================

const (
	legacyBackupSuffix = ".bak"
	defaultFPS         = 60.0
	defaultVolume      = 100.0
	defaultLayer       = "bottom"
)

// defaultEngineOptions returns the engine options of a new config. Each call returns a new map.
func defaultEngineOptions() map[string]any {
	return map[string]any{
		"--fps":    defaultFPS,
		"--volume": defaultVolume,
		"--layer":  defaultLayer,
	}
}

// ============================
// Types
// ============================

// legacyEngineOption maps one old config.json key to the engineOptions name that replaces it.
type legacyEngineOption struct {
	key     string
	name    string
	convert func(raw json.RawMessage) (any, bool)
}

// ============================
// Helpers
// ============================

// decodeLegacy decodes one raw old value; ok is false when it has the wrong type.
func decodeLegacy[T any](raw json.RawMessage) (T, bool) {
	var value T
	err := json.Unmarshal(raw, &value)
	return value, err == nil
}

// flagValue keeps only a true flag.
func flagValue(raw json.RawMessage) (any, bool) {
	on, ok := decodeLegacy[bool](raw)
	return true, ok && on
}

// textValue keeps only a non-empty string.
func textValue(raw json.RawMessage) (any, bool) {
	text, ok := decodeLegacy[string](raw)
	return text, ok && text != ""
}

// positiveIntValue keeps only a whole number above zero.
func positiveIntValue(raw json.RawMessage) (any, bool) {
	number, ok := decodeLegacy[int](raw)
	return float64(number), ok && number > 0
}

// fpsValue keeps the frame rate; the old code treated 0 as 60.
func fpsValue(raw json.RawMessage) (any, bool) {
	fps, ok := decodeLegacy[int](raw)
	if ok && fps == 0 {
		return defaultFPS, true
	}
	return float64(fps), ok
}

// volumeValue keeps a volume number; a null volume was unset.
func volumeValue(raw json.RawMessage) (any, bool) {
	volume, ok := decodeLegacy[*float64](raw)
	if !ok || volume == nil {
		return nil, false
	}
	return *volume, true
}

// textListValue keeps a non-empty list of strings, as a JSON array.
func textListValue(raw json.RawMessage) (any, bool) {
	items, ok := decodeLegacy[[]string](raw)
	if !ok || len(items) == 0 {
		return nil, false
	}
	list := make([]any, 0, len(items))
	for _, item := range items {
		list = append(list, item)
	}
	return list, true
}

// ============================
// Main logic
// ============================

var legacyEngineOptions = []legacyEngineOption{
	{key: "FPS", name: "--fps", convert: fpsValue},
	{key: "SILENCE", name: "--silent", convert: flagValue},
	{key: "volume", name: "--volume", convert: volumeValue},
	{key: "noAutomute", name: "--noautomute", convert: flagValue},
	{key: "noAudioProcessing", name: "--no-audio-processing", convert: flagValue},
	{key: "scaling", name: "--scaling", convert: textValue},
	{key: "clamping", name: "--clamp", convert: textValue},
	{key: "layer", name: "--layer", convert: textValue},
	{key: "transition", name: "--transition", convert: textValue},
	{key: "transitionDuration", name: "--transition-duration", convert: positiveIntValue},
	{key: "transitionMode", name: "--transition-mode", convert: textValue},
	{key: "disableMouse", name: "--disable-mouse", convert: flagValue},
	{key: "disableParallax", name: "--disable-parallax", convert: flagValue},
	{key: "disableParticles", name: "--disable-particles", convert: flagValue},
	{key: "fullscreenPauseOnlyActive", name: "--fullscreen-pause-only-active", convert: flagValue},
	{key: "fullscreenPauseIgnoreAppIds", name: "--fullscreen-pause-ignore-appid", convert: textListValue},
}

// moveLegacyEngineOptions lays the old keys over the defaults. A missing key keeps its default.
// A present key that is off or unusable (false, empty, zero duration, wrong type) leaves no option.
func moveLegacyEngineOptions(raw map[string]json.RawMessage) map[string]any {
	options := defaultEngineOptions()
	for _, legacy := range legacyEngineOptions {
		value, present := raw[legacy.key]
		if !present {
			continue
		}
		if stored, ok := legacy.convert(value); ok {
			options[legacy.name] = stored
		} else {
			delete(options, legacy.name)
		}
	}
	return options
}

// writeLegacyBackup keeps the old file bytes once. An existing backup is never replaced.
func writeLegacyBackup(oldData []byte) error {
	backupPath := ConfigPath + legacyBackupSuffix
	_, err := os.Stat(backupPath)
	if err == nil {
		return nil
	}
	if !os.IsNotExist(err) {
		return err
	}
	return writeFileAtomic(backupPath, oldData)
}

// saveMovedConfig writes the moved config in the new shape, but only after the backup of the old bytes exists.
// When the backup fails nothing is written, and the moved values are used in memory only.
func saveMovedConfig(oldData []byte, conf AppConfig) {
	if err := writeLegacyBackup(oldData); err != nil {
		logger.Printf("Config backup failed, engine options kept in memory only: %v", err)
		return
	}
	if err := writeConfigLocked(conf); err != nil {
		logger.Printf("Failed to save moved engine options: %v", err)
	}
}
