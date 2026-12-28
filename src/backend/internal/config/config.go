package config

import (
	"encoding/json"
	"errors"
	"os"
	"os/exec"
	"path/filepath"
	"slices"
	"strings"
	"sync"
)

var (
	HomePath            string
	ConfigPath          string
	AutostartPath       string
	WorkshopPath        string
	WallpaperEnginePath string
	ExtraWallpaperPaths []string

	pathsMu sync.Mutex

	// configFileMu guards the config file: the one-time move and every write.
	configFileMu sync.Mutex

	corruptConfigPrompt struct {
		sync.Mutex
		displayed bool
	}
)

// ResolvedPaths returns the workshop and Wallpaper Engine paths as one
// consistent pair. EnsureInitialized publishes new paths under pathsMu, so a
// concurrent re-init (another request, the watcher, tray actions) can never
// expose the cleared half-way state that made LoadWallpapers stat "" and
// report a valid library as "Steam Workshop path not found".
func ResolvedPaths() (workshopPath string, wallpaperEnginePath string) {
	pathsMu.Lock()
	defer pathsMu.Unlock()
	return WorkshopPath, WallpaperEnginePath
}

// ResolvedExtraWallpaperPaths returns the wallpaper folders the user added.
func ResolvedExtraWallpaperPaths() []string {
	pathsMu.Lock()
	defer pathsMu.Unlock()
	return slices.Clone(ExtraWallpaperPaths)
}

func init() {
	InitPaths()
}

// InitPaths recomputes the home-based paths from the current environment.
// Tests call it after pointing HOME at a temp dir (see internal/testutil),
// because package init runs before TestMain can change the environment.
func InitPaths() {
	var err error
	HomePath, err = os.UserHomeDir()
	if err != nil {
		HomePath = os.Getenv("HOME")
	}

	ConfigPath = filepath.Join(HomePath, ".config/linux-wallpaperengine-gui/config.json")
	AutostartPath = filepath.Join(HomePath, ".config/autostart/linux-wallpaperengine-gui.desktop")
	WorkshopPath = ""
	WallpaperEnginePath = ""
}

// NewDefaultConfig returns a fresh default config. Each call gets its own maps and pointers,
// so unmarshalling into one config never mutates another.
func NewDefaultConfig() AppConfig {
	return AppConfig{
		EngineOptions:           defaultEngineOptions(),
		CustomArgs:              "",
		CustomArgsEnabled:       false,
		ScreenshotDelay:         5,
		Properties:              make(map[string]string),
		WallpaperProperties:     make(map[string]map[string]string),
		Playlist:                "",
		Autostart:               false,
		DynamicUiTheme:          true,
		DynamicSidebarTheme:     true,
		TransparentUi:           true,
		UiTransparency:          90,
		EnableScrollMask:        true,
		EnableGridWarpAnimation: true,
		ScrollSpeed:             1,
		DoubleClickApply:        false,
		HookEnabled:             false,
		HideTrayLabel:           false,
		WallpaperChangeCommand:  "",
		SteamPaths: []string{
			".local/share/Steam",
			".var/app/com.valvesoftware.Steam/.local/share/Steam",
			".steam/steam",
			".steam/root",
		},
		InstalledFilters: &FilterConfig{
			CategoryTags:   make(map[string]bool),
			RatingTags:     map[string]bool{"Everyone": true},
			ResolutionTags: make(map[string]bool),
			SourceTags:     make(map[string]bool),
			Tags:           make(map[string]bool),
			TypeTags:       make(map[string]bool),
			UtilityTags:    make(map[string]bool),
			Sort:           "priority",
			Descending:     true,
		},
		WorkshopFilters: &FilterConfig{
			CategoryTags:   make(map[string]bool),
			RatingTags:     map[string]bool{"Everyone": true, "Questionable": false, "Mature": false},
			ResolutionTags: make(map[string]bool),
			SourceTags:     make(map[string]bool),
			Tags:           make(map[string]bool),
			TypeTags:       make(map[string]bool),
			UtilityTags:    make(map[string]bool),
			Sort:           "priority",
			Descending:     true,
		},
	}
}

type corruptConfigAction int

const (
	cancelCorruptConfigAction corruptConfigAction = iota
	resetCorruptConfigAction
	openCorruptConfigInEditorAction
)

func showCorruptConfigPrompt() corruptConfigAction {
	const editorButton = "Open in editor"
	const message = "Config file is corrupted. Reset it to defaults or open it in an editor to fix it manually?"

	// Try zenity first (common on GNOME/GTK environments). Its extra button
	// writes its label to stdout, while the primary button writes nothing.
	if _, err := exec.LookPath("zenity"); err == nil {
		output, err := exec.Command(
			"zenity",
			"--question",
			"--title=Config Error",
			"--text="+message,
			"--ok-label=Reset to defaults",
			"--cancel-label=Cancel",
			"--extra-button="+editorButton,
		).Output()
		if err != nil {
			return cancelCorruptConfigAction
		}
		if strings.TrimSpace(string(output)) == editorButton {
			return openCorruptConfigInEditorAction
		}
		return resetCorruptConfigAction
	}

	// Fall back to kdialog on KDE. "No" is repurposed as the editor option.
	if _, err := exec.LookPath("kdialog"); err == nil {
		cmd := exec.Command(
			"kdialog",
			"--title", "Config Error",
			"--yesnocancel", message,
			"--yes-label", "Reset to defaults",
			"--no-label", editorButton,
			"--cancel-label", "Cancel",
		)
		if err := cmd.Run(); err == nil {
			return resetCorruptConfigAction
		} else {
			var exitErr *exec.ExitError
			if errors.As(err, &exitErr) && exitErr.ExitCode() == 1 {
				return openCorruptConfigInEditorAction
			}
		}
	}

	return cancelCorruptConfigAction
}

// showCorruptConfigDialog is a variable so tests can replace the dialog.
var showCorruptConfigDialog = showCorruptConfigPrompt

// showCorruptConfigPromptOnce shows the dialog once. The mutex is released before the dialog runs,
// so a second caller gets the cancel action at once instead of waiting.
func showCorruptConfigPromptOnce() corruptConfigAction {
	corruptConfigPrompt.Lock()
	if corruptConfigPrompt.displayed {
		corruptConfigPrompt.Unlock()
		return cancelCorruptConfigAction
	}
	corruptConfigPrompt.displayed = true
	corruptConfigPrompt.Unlock()

	return showCorruptConfigDialog()
}

func clearCorruptConfigPrompt() {
	corruptConfigPrompt.Lock()
	defer corruptConfigPrompt.Unlock()

	corruptConfigPrompt.displayed = false
}

func resolvePath(p string) string {
	if p == "" {
		return ""
	}
	if filepath.IsAbs(p) || strings.HasPrefix(p, "/") {
		return p
	}
	if strings.HasPrefix(p, "~/") {
		return filepath.Join(HomePath, p[2:])
	}
	return filepath.Join(HomePath, p)
}

// ============================
// Path detection
// ============================

const (
	workshopSuffix        = "steamapps/workshop/content/431960"
	wallpaperEngineSuffix = "steamapps/common/wallpaper_engine"
	workshopFromEngine    = "../../workshop/content/431960"
	wallpaperEngineAssets = "assets"
)

func isDir(path string) bool {
	info, err := os.Stat(path)
	return err == nil && info.IsDir()
}

func isWallpaperEngineDir(path string) bool {
	return isDir(filepath.Join(path, wallpaperEngineAssets))
}

// acceptDir returns path when accept holds for it, otherwise "".
func acceptDir(path string, accept func(string) bool) string {
	if path == "" || !accept(path) {
		return ""
	}
	return path
}

// findInSteamPaths returns the first steam library candidate accepted by accept, otherwise "".
func findInSteamPaths(steamPaths []string, suffix string, accept func(string) bool) string {
	for _, steamPath := range steamPaths {
		candidate := filepath.Join(resolvePath(steamPath), suffix)
		if accept(candidate) {
			return candidate
		}
	}
	return ""
}

// resolveWallpaperEngineDir uses the typed folder only when it is valid; a typed folder never falls back to detection.
func resolveWallpaperEngineDir(conf AppConfig, steamPaths []string) string {
	if conf.WallpaperEngineDir != "" {
		return acceptDir(resolvePath(conf.WallpaperEngineDir), isWallpaperEngineDir)
	}
	return findInSteamPaths(steamPaths, wallpaperEngineSuffix, isWallpaperEngineDir)
}

// resolveWorkshopDir uses the typed folder only when it is valid; a typed folder never falls back to derivation or detection.
func resolveWorkshopDir(conf AppConfig, wallpaperEnginePath string, steamPaths []string) string {
	if conf.WorkshopDir != "" {
		return acceptDir(resolvePath(conf.WorkshopDir), isDir)
	}
	if wallpaperEnginePath != "" {
		derived := acceptDir(filepath.Join(wallpaperEnginePath, workshopFromEngine), isDir)
		if derived != "" {
			return derived
		}
	}
	return findInSteamPaths(steamPaths, workshopSuffix, isDir)
}

func EnsureInitialized() error {
	// Try to get from config first
	conf, err := ReadConfig()
	if err != nil {
		return err
	}

	steamPaths := conf.SteamPaths
	if len(steamPaths) == 0 {
		steamPaths = NewDefaultConfig().SteamPaths
	}

	// Resolve into locals and publish once under pathsMu: clearing the
	// globals up front let concurrent readers observe "" mid-detection.
	wallpaperEnginePath := resolveWallpaperEngineDir(conf, steamPaths)
	workshopPath := resolveWorkshopDir(conf, wallpaperEnginePath, steamPaths)

	extraWallpaperPaths := make([]string, 0, len(conf.ExtraWallpaperDirs))
	for _, dir := range conf.ExtraWallpaperDirs {
		if resolved := resolvePath(dir); resolved != "" {
			extraWallpaperPaths = append(extraWallpaperPaths, resolved)
		}
	}

	pathsMu.Lock()
	WorkshopPath = workshopPath
	WallpaperEnginePath = wallpaperEnginePath
	ExtraWallpaperPaths = extraWallpaperPaths
	pathsMu.Unlock()

	return nil
}

// ReadConfig returns the stored config. The first read of an old-shape file moves its engine settings
// into engineOptions and saves the new shape; the move runs once under configFileMu.
func ReadConfig() (AppConfig, error) {
	conf, parseErr, err := loadConfig()
	if err != nil {
		return conf, err
	}
	if parseErr == nil {
		clearCorruptConfigPrompt()
		return conf, nil
	}
	return recoverCorruptConfig(parseErr)
}

// loadConfig reads and parses the file under configFileMu. A corrupt file is returned as parseErr,
// not as err, so the dialog runs without the lock held.
func loadConfig() (conf AppConfig, parseErr error, err error) {
	configFileMu.Lock()
	defer configFileMu.Unlock()

	data, readErr := os.ReadFile(ConfigPath)
	if readErr != nil {
		if os.IsNotExist(readErr) {
			defaults := NewDefaultConfig()
			if werr := writeConfigLocked(defaults); werr != nil {
				return defaults, nil, werr
			}
			return defaults, nil, nil
		}
		return NewDefaultConfig(), nil, readErr
	}
	conf, parseErr = parseConfig(data)
	return conf, parseErr, nil
}

// parseConfig decodes the config bytes. An old-shape file (no engineOptions key) gets its settings moved.
func parseConfig(data []byte) (AppConfig, error) {
	conf := NewDefaultConfig()
	conf.EngineOptions = nil
	if err := json.Unmarshal(data, &conf); err != nil {
		return conf, err
	}

	var raw map[string]json.RawMessage
	if err := json.Unmarshal(data, &raw); err != nil {
		return conf, err
	}
	if _, present := raw["engineOptions"]; present {
		return conf, nil
	}

	conf.EngineOptions = moveLegacyEngineOptions(raw)
	saveMovedConfig(data, conf)
	return conf, nil
}

// recoverCorruptConfig asks the user what to do with an unreadable file and returns the defaults.
// It runs without configFileMu held, so other readers and writers are not blocked by the dialog.
func recoverCorruptConfig(parseErr error) (AppConfig, error) {
	switch showCorruptConfigPromptOnce() {
	case resetCorruptConfigAction:
		return resetCorruptConfig(parseErr)
	case openCorruptConfigInEditorAction:
		if openErr := OpenConfigEditor(); openErr != nil {
			return NewDefaultConfig(), openErr
		}
	}
	return NewDefaultConfig(), parseErr
}

// resetCorruptConfig writes the defaults, unless the file was repaired while the dialog was open.
func resetCorruptConfig(parseErr error) (AppConfig, error) {
	configFileMu.Lock()
	defer configFileMu.Unlock()

	if data, err := os.ReadFile(ConfigPath); err == nil {
		if repaired, err := parseConfig(data); err == nil {
			clearCorruptConfigPrompt()
			return repaired, nil
		}
	}
	defaults := NewDefaultConfig()
	if werr := writeConfigLocked(defaults); werr == nil {
		clearCorruptConfigPrompt()
		return defaults, nil
	}
	return NewDefaultConfig(), parseErr
}

func WriteConfig(conf AppConfig) error {
	configFileMu.Lock()
	defer configFileMu.Unlock()
	return writeConfigLocked(conf)
}

// writeConfigLocked is WriteConfig for callers that hold configFileMu.
func writeConfigLocked(conf AppConfig) error {
	dir := filepath.Dir(ConfigPath)
	if _, err := os.Stat(dir); os.IsNotExist(err) {
		if err := os.MkdirAll(dir, 0755); err != nil {
			return err
		}
	}

	data, err := json.MarshalIndent(conf, "", "  ")
	if err != nil {
		return err
	}

	target, err := configWriteTarget()
	if err != nil {
		return err
	}
	return writeFileAtomic(target, data)
}

// configWriteTarget is the file that gets written: config.json itself, or the file a symlink points to.
func configWriteTarget() (string, error) {
	info, err := os.Lstat(ConfigPath)
	if err != nil {
		if os.IsNotExist(err) {
			return ConfigPath, nil
		}
		return "", err
	}
	if info.Mode()&os.ModeSymlink == 0 {
		return ConfigPath, nil
	}
	target, err := filepath.EvalSymlinks(ConfigPath)
	if err == nil {
		return target, nil
	}
	if !os.IsNotExist(err) {
		return "", err
	}
	return danglingLinkTarget(ConfigPath)
}

// danglingLinkTarget returns the path a dangling symlink points to, so the write creates that file and the link stays.
func danglingLinkTarget(link string) (string, error) {
	target, err := os.Readlink(link)
	if err != nil {
		return "", err
	}
	if filepath.IsAbs(target) {
		return target, nil
	}
	return filepath.Join(filepath.Dir(link), target), nil
}

// writeFileAtomic writes a temp file next to path and renames it over path. It keeps the existing mode, or 0644 for a new file.
func writeFileAtomic(path string, data []byte) error {
	mode := os.FileMode(0644)
	if info, err := os.Stat(path); err == nil {
		mode = info.Mode().Perm()
	}

	temp, err := os.CreateTemp(filepath.Dir(path), filepath.Base(path)+".tmp-*")
	if err != nil {
		return err
	}
	tempPath := temp.Name()
	defer func() { _ = os.Remove(tempPath) }()

	if _, err := temp.Write(data); err != nil {
		_ = temp.Close()
		return err
	}
	if err := temp.Close(); err != nil {
		return err
	}
	if err := os.Chmod(tempPath, mode); err != nil {
		return err
	}
	return os.Rename(tempPath, path)
}

func GetConfig() (AppConfig, error) {
	return ReadConfig()
}

func OpenConfigEditor() error {
	cmd := exec.Command("xdg-open", ConfigPath)
	return cmd.Start()
}
