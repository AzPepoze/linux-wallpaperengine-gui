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
		FPS:                     60,
		Silence:                 false,
		CustomArgs:              "",
		CustomArgsEnabled:       false,
		Volume:                  newFloat(100),
		NoAutomute:              false,
		NoAudioProcessing:       false,
		Scaling:                 "default",
		Clamping:                "clamp",
		Layer:                   "bottom",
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

func showCorruptConfigPromptOnce() corruptConfigAction {
	corruptConfigPrompt.Lock()
	defer corruptConfigPrompt.Unlock()

	if corruptConfigPrompt.displayed {
		return cancelCorruptConfigAction
	}

	corruptConfigPrompt.displayed = true
	return showCorruptConfigPrompt()
}

func clearCorruptConfigPrompt() {
	corruptConfigPrompt.Lock()
	defer corruptConfigPrompt.Unlock()

	corruptConfigPrompt.displayed = false
}

func newFloat(f float64) *float64 {
	return &f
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

func EnsureInitialized() error {
	// Try to get from config first
	conf, err := ReadConfig()
	if err != nil {
		return err
	}

	// Resolve into locals and publish once under pathsMu: clearing the
	// globals up front let concurrent readers observe "" mid-detection.
	workshopPath := ""
	wallpaperEnginePath := ""

	workshopSuffix := "steamapps/workshop/content/431960"
	wallpaperEngineSuffix := "steamapps/common/wallpaper_engine"
	steamPaths := conf.SteamPaths
	if len(steamPaths) == 0 {
		steamPaths = NewDefaultConfig().SteamPaths
	}

	// 1. Resolve Wallpaper Engine Path
	if conf.WallpaperEngineDir != "" {
		wallpaperEnginePath = resolvePath(conf.WallpaperEngineDir)
	}

	if wallpaperEnginePath == "" {
		// Auto-detect from steam paths
		for _, p := range steamPaths {
			steamRoot := resolvePath(p)
			fullPath := filepath.Join(steamRoot, wallpaperEngineSuffix)
			if _, err := os.Stat(fullPath); err == nil {
				wallpaperEnginePath = fullPath
				break
			}
		}
	}

	// 2. Resolve Workshop Path
	if conf.WorkshopDir != "" {
		workshopPath = resolvePath(conf.WorkshopDir)
	}

	// Try to derive workshop from assets if still missing
	if workshopPath == "" && wallpaperEnginePath != "" {
		derived := filepath.Join(wallpaperEnginePath, "../../workshop/content/431960")
		if _, err := os.Stat(derived); err == nil {
			workshopPath = derived
		}
	}

	if workshopPath == "" {
		// Auto-detect from steam paths
		for _, p := range steamPaths {
			steamRoot := resolvePath(p)
			fullPath := filepath.Join(steamRoot, workshopSuffix)
			if _, err := os.Stat(fullPath); err == nil {
				workshopPath = fullPath
				break
			}
		}
	}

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

func ReadConfig() (AppConfig, error) {
	data, err := os.ReadFile(ConfigPath)
	if err != nil {
		if os.IsNotExist(err) {
			defaults := NewDefaultConfig()
			if werr := WriteConfig(defaults); werr != nil {
				return defaults, werr
			}
			clearCorruptConfigPrompt()
			return defaults, nil
		}
		return NewDefaultConfig(), err
	}

	conf := NewDefaultConfig()
	if err := json.Unmarshal(data, &conf); err != nil {
		switch showCorruptConfigPromptOnce() {
		case resetCorruptConfigAction:
			defaults := NewDefaultConfig()
			if werr := WriteConfig(defaults); werr == nil {
				clearCorruptConfigPrompt()
				return defaults, nil
			}
		case openCorruptConfigInEditorAction:
			if openErr := OpenConfigEditor(); openErr != nil {
				return NewDefaultConfig(), openErr
			}
		}
		return NewDefaultConfig(), err
	}

	// Merge with defaults if necessary
	if conf.FPS == 0 {
		conf.FPS = 60
	}

	clearCorruptConfigPrompt()
	return conf, nil
}

func WriteConfig(conf AppConfig) error {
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

	return os.WriteFile(ConfigPath, data, 0644)
}

func GetConfig() (AppConfig, error) {
	return ReadConfig()
}

func OpenConfigEditor() error {
	cmd := exec.Command("xdg-open", ConfigPath)
	return cmd.Start()
}
