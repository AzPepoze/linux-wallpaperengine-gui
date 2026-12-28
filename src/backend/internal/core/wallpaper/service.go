package wallpaper

import (
	"fmt"
	"maps"
	"os"
	"os/exec"
	"path/filepath"
	"slices"
	"strconv"
	"strings"
	"sync"
	"sync/atomic"

	"linux-wallpaperengine-gui/src/backend/internal/config"
	"linux-wallpaperengine-gui/src/backend/internal/logger"
	"linux-wallpaperengine-gui/src/backend/internal/platform/display"
	"linux-wallpaperengine-gui/src/backend/internal/platform/engine"
	"linux-wallpaperengine-gui/src/backend/internal/platform/process"
)

type Service struct {
	processManager *process.Manager
	wallpapers     map[string]WallpaperData
	applyMu        sync.Mutex
	applyWait      sync.WaitGroup
	streamSeq      atomic.Int64
}

func NewService(processManager *process.Manager) *Service {
	return &Service{
		processManager: processManager,
	}
}

func (service *Service) KillAllWallpapers() {
	service.processManager.KillAll()
}

func (service *Service) KillWallpaperByFolderName(folderName string) {
	service.processManager.KillByFolderName(folderName)
}

func (service *Service) ApplyWallpapers() error {
	// Serialize applies: LoadWallpapers applies in the background while a user apply may arrive.
	service.applyMu.Lock()
	defer service.applyMu.Unlock()

	if err := config.EnsureInitialized(); err != nil {
		return err
	}

	appConfig, err := config.ReadConfig()
	if err != nil {
		return err
	}

	executable := engine.ResolveExecutable(appConfig.CustomExecutableLocation)
	service.processManager.SetControlSocketHandoff(engine.Detect(executable))
	options := engine.Options(executable)

	availableScreens, err := display.GetScreens()
	if err != nil {
		return err
	}

	service.ensureScreensConfig(&appConfig, availableScreens)

	activeScreens := service.getActiveScreens(appConfig, availableScreens)

	desiredWallpapers := []process.DesiredWallpaper{}

	if appConfig.SpanMode {
		var screenNames []string
		for _, screen := range activeScreens {
			screenNames = append(screenNames, screen.Name)
		}
		if len(screenNames) < 2 {
			return fmt.Errorf("screen span requires at least two connected displays (found %d)", len(screenNames))
		}

		wallpaperID := ""
		if appConfig.GlobalWallpaper != nil && *appConfig.GlobalWallpaper != "" {
			wallpaperID = *appConfig.GlobalWallpaper
		} else {
			for _, screen := range activeScreens {
				if screen.Wallpaper != nil && *screen.Wallpaper != "" {
					wallpaperID = *screen.Wallpaper
					break
				}
			}
		}

		if wallpaperID != "" {
			desiredWallpapers = append(desiredWallpapers, service.buildSpanWallpaperCommand(appConfig, options, screenNames, wallpaperID))
		}
	} else {
		for _, screen := range activeScreens {
			wallpaperID := service.getEffectiveWallpaperID(appConfig, screen)
			if wallpaperID == "" {
				continue
			}

			desiredWallpapers = append(desiredWallpapers, service.buildWallpaperCommand(appConfig, options, screen.Name, wallpaperID))
		}
	}

	service.processManager.UpdateWallpapers(desiredWallpapers)

	if appConfig.HookEnabled && appConfig.WallpaperChangeCommand != "" {
		if service.wallpapers == nil {
			service.wallpapers, _ = GetWallpapers()
		}

		if appConfig.SpanMode {
			var screenNames []string
			for _, screen := range activeScreens {
				screenNames = append(screenNames, screen.Name)
			}
			spanScreenNames := strings.Join(screenNames, ",")
			wallpaperID := ""
			if appConfig.GlobalWallpaper != nil && *appConfig.GlobalWallpaper != "" {
				wallpaperID = *appConfig.GlobalWallpaper
			} else if len(activeScreens) > 0 && activeScreens[0].Wallpaper != nil {
				wallpaperID = *activeScreens[0].Wallpaper
			}

			if wallpaperID != "" {
				if wd, ok := service.wallpapers[wallpaperID]; ok && wd.ProjectData != nil && wd.ProjectData.Preview != "" {
					pd := wd.ProjectData
					previewPath := filepath.Join(ResolveWallpaperDir(wallpaperID), pd.Preview)
					var videoPath string
					isVideo := "false"
					if pd.Type == "Video" && pd.File != "" {
						videoPath = filepath.Join(ResolveWallpaperDir(wallpaperID), pd.File)
						isVideo = "true"
					}

					cmd := appConfig.WallpaperChangeCommand
					cmd = strings.ReplaceAll(cmd, "$PREVIEW_PATH", previewPath)
					cmd = strings.ReplaceAll(cmd, "$VIDEO_PATH", videoPath)
					cmd = strings.ReplaceAll(cmd, "$IS_VIDEO", isVideo)
					cmd = strings.ReplaceAll(cmd, "$WALLPAPER_TITLE", pd.Title)
					cmd = strings.ReplaceAll(cmd, "$WALLPAPER_TYPE", pd.Type)
					cmd = strings.ReplaceAll(cmd, "$WALLPAPER_ID", wallpaperID)
					cmd = strings.ReplaceAll(cmd, "$SCREEN_NAME", spanScreenNames)
					logger.Printf("Running hook command for span wallpaper %s on %s: %s", wallpaperID, spanScreenNames, cmd)

					go service.runHookCommand(cmd, wallpaperID, spanScreenNames)
				}
			}
		} else {
			for _, screen := range activeScreens {
				wallpaperID := service.getEffectiveWallpaperID(appConfig, screen)
				if wallpaperID == "" {
					continue
				}

				wd, ok := service.wallpapers[wallpaperID]
				if !ok || wd.ProjectData == nil || wd.ProjectData.Preview == "" {
					continue
				}
				pd := wd.ProjectData

				previewPath := filepath.Join(ResolveWallpaperDir(wallpaperID), pd.Preview)
				var videoPath string
				isVideo := "false"
				if pd.Type == "Video" && pd.File != "" {
					videoPath = filepath.Join(ResolveWallpaperDir(wallpaperID), pd.File)
					isVideo = "true"
				}

				cmd := appConfig.WallpaperChangeCommand
				cmd = strings.ReplaceAll(cmd, "$PREVIEW_PATH", previewPath)
				cmd = strings.ReplaceAll(cmd, "$VIDEO_PATH", videoPath)
				cmd = strings.ReplaceAll(cmd, "$IS_VIDEO", isVideo)
				cmd = strings.ReplaceAll(cmd, "$WALLPAPER_TITLE", pd.Title)
				cmd = strings.ReplaceAll(cmd, "$WALLPAPER_TYPE", pd.Type)
				cmd = strings.ReplaceAll(cmd, "$WALLPAPER_ID", wallpaperID)
				cmd = strings.ReplaceAll(cmd, "$SCREEN_NAME", screen.Name)
				logger.Printf("Running hook command for %s on %s: %s", wallpaperID, screen.Name, cmd)

				go service.runHookCommand(cmd, wallpaperID, screen.Name)
			}
		}
	}

	return nil
}

func (service *Service) runHookCommand(cmd, id, screenName string) {
	parts := strings.Fields(cmd)
	if len(parts) == 0 {
		logger.Printf("hook command empty for %s on %s", id, screenName)
		return
	}
	execPath := parts[0]
	args := parts[1:]
	out, err := exec.Command(execPath, args...).CombinedOutput()
	if err != nil {
		logger.Printf("hook command failed for %s on %s: %v\n%s", id, screenName, err, string(out))
	} else {
		logger.Printf("hook command succeeded for %s on %s\n%s", id, screenName, string(out))
	}
}

func (service *Service) ensureScreensConfig(appConfig *config.AppConfig, availableScreens []string) {
	var fallbackWallpaper *string
	for _, screen := range appConfig.Screens {
		if screen.Wallpaper != nil {
			fallbackWallpaper = screen.Wallpaper
			break
		}
	}

	existingScreens := make(map[string]bool)
	for _, screen := range appConfig.Screens {
		existingScreens[screen.Name] = true
	}

	configChanged := false
	for _, screenName := range availableScreens {
		if !existingScreens[screenName] {
			newScreen := config.ScreenConfig{Name: screenName}
			if fallbackWallpaper != nil {
				newScreen.Wallpaper = fallbackWallpaper
				logger.Printf("Auto-assigning wallpaper to new screen %s: %s", screenName, *fallbackWallpaper)
			}
			appConfig.Screens = append(appConfig.Screens, newScreen)
			configChanged = true
		}
	}

	if configChanged {
		if err := config.WriteConfig(*appConfig); err != nil {
			logger.Printf("Failed to update config with new screens: %v", err)
		}
	}
}

func (service *Service) getActiveScreens(appConfig config.AppConfig, availableScreens []string) []config.ScreenConfig {
	var activeScreens []config.ScreenConfig
	connectedScreensInConfig := make(map[string]config.ScreenConfig)
	for _, screen := range appConfig.Screens {
		connectedScreensInConfig[screen.Name] = screen
	}

	for _, screenName := range availableScreens {
		if screen, ok := connectedScreensInConfig[screenName]; ok {
			activeScreens = append(activeScreens, screen)
		}
	}
	return activeScreens
}

func (service *Service) getEffectiveWallpaperID(appConfig config.AppConfig, screen config.ScreenConfig) string {
	if appConfig.CloneMode && appConfig.GlobalWallpaper != nil {
		return *appConfig.GlobalWallpaper
	}
	if screen.Wallpaper != nil {
		return *screen.Wallpaper
	}
	return ""
}

func (service *Service) buildSpanWallpaperCommand(appConfig config.AppConfig, options engine.OptionList, screenNames []string, wallpaperID string) process.DesiredWallpaper {
	screenSpanArg := strings.Join(screenNames, ",")
	return service.buildDesiredWallpaper(appConfig, options, "__SPAN__", []string{"--screen-span", screenSpanArg}, wallpaperID)
}

func (service *Service) buildWallpaperCommand(appConfig config.AppConfig, options engine.OptionList, screenName string, wallpaperID string) process.DesiredWallpaper {
	return service.buildDesiredWallpaper(appConfig, options, screenName, []string{"-r", screenName}, wallpaperID)
}

func (service *Service) buildDesiredWallpaper(appConfig config.AppConfig, options engine.OptionList, screen string, screenArgs []string, wallpaperID string) process.DesiredWallpaper {
	execPath, args, cmdStr := service.buildWallpaperCommandInternal(appConfig, options, screenArgs, wallpaperID)
	return process.DesiredWallpaper{
		Screen:           screen,
		Exec:             execPath,
		Args:             args,
		Command:          cmdStr,
		Wallpaper:        wallpaperID,
		RestartKey:       restartKey(appConfig, options, screenArgs),
		SameWallpaperKey: sameWallpaperKey(appConfig, wallpaperID),
		PropertyNames:    propertyNames(appConfig, wallpaperID),
	}
}

func (service *Service) buildWallpaperCommandInternal(appConfig config.AppConfig, options engine.OptionList, screenArgs []string, wallpaperID string) (string, []string, string) {
	executable := engine.ResolveExecutable(appConfig.CustomExecutableLocation)

	wallpaperPath := ResolveWallpaperDir(wallpaperID)

	// Build arguments as a slice to avoid shell interpolation
	arguments := append([]string{wallpaperPath}, screenArgs...)
	arguments = append(arguments, engineArguments(options, appConfig.EngineOptions)...)

	if _, supported := options.Find("--no-fullscreen-pause"); supported && appConfig.NoFullscreenPause {
		arguments = append(arguments, "--no-fullscreen-pause")
	}

	if appConfig.Screenshot != "" {
		arguments = append(arguments, "--screenshot", appConfig.Screenshot)

		if appConfig.ScreenshotDelay != 0 {
			arguments = append(arguments, "--screenshot-delay", strconv.Itoa(appConfig.ScreenshotDelay))
		}
	}

	arguments = append(arguments, assetsDirArguments()...)

	if appConfig.DumpStructure {
		arguments = append(arguments, "--dump-structure")
	}

	for key, value := range wallpaperProperties(appConfig, wallpaperID) {
		arguments = append(arguments, "--set-property", fmt.Sprintf("%s=%s", key, value))
	}

	arguments = append(arguments, customArguments(appConfig)...)

	cmdStr := fmt.Sprintf("%s %s", executable, strings.Join(arguments, " "))
	return executable, arguments, cmdStr
}

// wallpaperProperties returns the property values for a wallpaper, or the shared ones when it has none of its own.
func wallpaperProperties(appConfig config.AppConfig, wallpaperID string) map[string]string {
	properties, ok := appConfig.WallpaperProperties[wallpaperID]
	if !ok {
		return appConfig.Properties
	}
	return properties
}

// propertyNames returns the sorted names of the property values sent to the engine.
func propertyNames(appConfig config.AppConfig, wallpaperID string) []string {
	return slices.Sorted(maps.Keys(wallpaperProperties(appConfig, wallpaperID)))
}

// customArguments splits the custom arguments by whitespace when they are enabled.
func customArguments(appConfig config.AppConfig) []string {
	if !appConfig.CustomArgsEnabled || appConfig.CustomArgs == "" {
		return nil
	}
	return strings.Fields(appConfig.CustomArgs)
}

// assetsDirArguments points the engine at the Wallpaper Engine assets when the folder is known.
func assetsDirArguments() []string {
	_, wallpaperEnginePath := config.ResolvedPaths()
	if wallpaperEnginePath == "" {
		return nil
	}
	return []string{"--assets-dir", filepath.Join(wallpaperEnginePath, "assets")}
}

// restartKeyOptions are the settings that change the restart key only by being set or unset.
var restartKeyOptions = []string{"--fps", "--scaling", "--audio-device"}

// restartKey lists what a running engine cannot take live: screen, assets, custom arguments,
// non-live engine options, and whether each restartKeyOptions setting is set.
func restartKey(appConfig config.AppConfig, options engine.OptionList, screenArgs []string) string {
	notLive := func(option engine.Option) bool { return !option.Live }
	parts := slices.Concat(
		screenArgs,
		assetsDirArguments(),
		customArguments(appConfig),
		engineArgumentsWhere(options, appConfig.EngineOptions, notLive),
		setFlags(appConfig.EngineOptions, restartKeyOptions),
	)
	return strings.Join(parts, " ")
}

// setFlags reports, for each name, whether its stored value counts as set.
func setFlags(values map[string]any, names []string) []string {
	flags := make([]string, 0, len(names))
	for _, name := range names {
		flags = append(flags, fmt.Sprintf("%s=%t", name, isSet(values[name])))
	}
	return flags
}

// isSet is false for a missing or null value, empty text and zero.
func isSet(value any) bool {
	switch typed := value.(type) {
	case nil:
		return false
	case string:
		return typed != ""
	case float64:
		return typed != 0
	}
	return true
}

// sameWallpaperKey is the fps of a web wallpaper, the only kind whose fps changes without a restart; other wallpapers get "".
func sameWallpaperKey(appConfig config.AppConfig, wallpaperID string) string {
	data, ok := LookupWallpaper(wallpaperID)
	if !ok || data.ProjectData == nil || data.ProjectData.Type != "Web" {
		return ""
	}
	fps, ok := appConfig.EngineOptions["--fps"].(float64)
	if !ok {
		return ""
	}
	return formatNumber(fps)
}

// engineArguments returns the engine flags for the stored values, in option list order.
func engineArguments(options engine.OptionList, values map[string]any) []string {
	return engineArgumentsWhere(options, values, func(engine.Option) bool { return true })
}

// engineArgumentsWhere is engineArguments limited to the options keep accepts.
func engineArgumentsWhere(options engine.OptionList, values map[string]any, keep func(engine.Option) bool) []string {
	silent := silentOn(options, values)
	var arguments []string
	for _, group := range options.Groups {
		for _, option := range group.Options {
			if !option.Setting || !keep(option) {
				continue
			}
			if silent && slices.Contains(option.Names, "--volume") {
				continue
			}
			value, found := storedValue(option, values)
			if !found {
				continue
			}
			arguments = append(arguments, optionArguments(option, value)...)
		}
	}
	return arguments
}

// silentOn reports whether the option named --silent is stored as on.
func silentOn(options engine.OptionList, values map[string]any) bool {
	silent, ok := options.Find("--silent")
	if !ok {
		return false
	}
	value, found := storedValue(silent, values)
	return found && isOn(value)
}

// storedValue returns the first non-null value stored under any name of the option.
func storedValue(option engine.Option, values map[string]any) (any, bool) {
	for _, name := range option.Names {
		if value, ok := values[name]; ok && value != nil {
			return value, true
		}
	}
	return nil, false
}

// optionArguments returns the flag and value for one stored value, or nothing when the value does not fit the option kind.
func optionArguments(option engine.Option, value any) []string {
	name := option.Names[0]
	switch option.Kind {
	case "flag":
		if isOn(value) {
			return []string{name}
		}
	case "int", "real":
		if number, ok := value.(float64); ok {
			return []string{name, formatNumber(number)}
		}
	case "string":
		if text, ok := value.(string); ok && text != "" {
			return []string{name, text}
		}
	case "enum":
		if text, ok := value.(string); ok && text != "" && choiceAllowed(option, text) {
			return []string{name, text}
		}
	case "repeat":
		return repeatArguments(name, value)
	}
	return nil
}

// choiceAllowed is true when the option has no choice list, or the text is one of its choices.
func choiceAllowed(option engine.Option, text string) bool {
	return len(option.Choices) == 0 || slices.Contains(option.Choices, text)
}

// repeatArguments repeats the flag once for each text entry of the list.
func repeatArguments(name string, value any) []string {
	items, ok := value.([]any)
	if !ok {
		return nil
	}
	var arguments []string
	for _, item := range items {
		if text, ok := item.(string); ok {
			arguments = append(arguments, name, text)
		}
	}
	return arguments
}

func isOn(value any) bool {
	on, ok := value.(bool)
	return ok && on
}

// formatNumber writes whole numbers without a decimal point.
func formatNumber(number float64) string {
	return strconv.FormatFloat(number, 'f', -1, 64)
}

// LoadWallpapers returns the list metadata. The wallpapers themselves come from StreamWallpapers.
func (service *Service) LoadWallpapers() (map[string]interface{}, error) {
	if err := config.EnsureInitialized(); err != nil {
		return nil, err
	}
	appConfig, _ := config.GetConfig()
	workshopPath, wallpaperEnginePath := config.ResolvedPaths()
	workshopPathValid := false
	if workshopPath != "" {
		if _, err := os.Stat(workshopPath); err == nil {
			workshopPathValid = true
		}
	}

	wallpaperEnginePathValid := false
	if wallpaperEnginePath != "" {
		if _, err := os.Stat(wallpaperEnginePath); err == nil {
			wallpaperEnginePathValid = true
		}
	}

	availableScreens, _ := display.GetScreens()
	connectedSet := make(map[string]bool)
	for _, screenName := range availableScreens {
		connectedSet[screenName] = true
	}

	var initialWallpaper interface{}
	if (appConfig.SpanMode || appConfig.CloneMode) && appConfig.GlobalWallpaper != nil {
		if data, ok := LookupWallpaper(*appConfig.GlobalWallpaper); ok {
			initialWallpaper = map[string]interface{}{
				"projectData": data.ProjectData,
				"previewPath": data.PreviewPath,
				"folderName":  *appConfig.GlobalWallpaper,
			}
		}
	}

	if initialWallpaper == nil {
		for _, screen := range appConfig.Screens {
			if connectedSet[screen.Name] && screen.Wallpaper != nil {
				if data, ok := LookupWallpaper(*screen.Wallpaper); ok {
					initialWallpaper = map[string]interface{}{
						"projectData": data.ProjectData,
						"previewPath": data.PreviewPath,
						"folderName":  *screen.Wallpaper,
					}
					break
				}
			}
		}
	}

	return map[string]interface{}{
		"selectedWallpaper":        initialWallpaper,
		"workshopPathValid":        workshopPathValid,
		"wallpaperEnginePathValid": wallpaperEnginePathValid,
	}, nil
}

// NextStreamID returns a new id for one wallpaper list stream.
func (service *Service) NextStreamID() int64 {
	return service.streamSeq.Add(1)
}

// StreamWallpapers scans every wallpaper and passes each batch to emit.
// Once the scan succeeds, the saved wallpapers are applied in the background.
func (service *Service) StreamWallpapers(emit func(batch map[string]WallpaperData) error) error {
	wallpapers := make(map[string]WallpaperData)
	err := ScanWallpapers(func(batch map[string]WallpaperData) error {
		maps.Copy(wallpapers, batch)
		return emit(batch)
	})
	if err != nil {
		return err
	}

	service.wallpapers = wallpapers
	service.applyWait.Add(1)
	go func() {
		defer service.applyWait.Done()
		if err := service.ApplyWallpapers(); err != nil {
			logger.Printf("Failed to apply wallpapers in LoadWallpapers: %v", err)
		}
	}()
	return nil
}

// WaitForApplies blocks until background applies from LoadWallpapers finish.
// Callers that swap config paths (tests) must wait before restoring them,
// or a late apply writes its snapshot to the restored path.
func (service *Service) WaitForApplies() {
	service.applyWait.Wait()
}

func (service *Service) StartPreview(wallpaperID string, geometry string) error {
	if geometry == "" {
		geometry = "0x0x1280x720"
	}

	if err := config.EnsureInitialized(); err != nil {
		return err
	}

	appConfig, err := config.ReadConfig()
	if err != nil {
		return err
	}

	executable := engine.ResolveExecutable(appConfig.CustomExecutableLocation)
	options := engine.Options(executable)
	screenArgs := []string{"-w", geometry}
	execPath, args, cmdStr := service.buildWallpaperCommandInternal(appConfig, options, screenArgs, wallpaperID)

	logger.Printf("Starting wallpaper preview for %s... (%s)", wallpaperID, cmdStr)
	service.processManager.UpdatePreview(execPath, args, cmdStr)
	return nil
}

func (service *Service) StopPreview() error {
	service.processManager.StopPreview()
	return nil
}

func (service *Service) IsPreviewRunning() bool {
	return service.processManager.IsPreviewRunning()
}
