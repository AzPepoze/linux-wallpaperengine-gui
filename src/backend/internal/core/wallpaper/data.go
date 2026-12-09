package wallpaper

import (
	"encoding/json"
	"fmt"
	"io/fs"
	"os"
	"path/filepath"
	"strings"
	"syscall"

	"linux-wallpaperengine-gui/src/backend/internal/config"
)

func GetWallpapers() (map[string]WallpaperData, error) {
	if err := config.EnsureInitialized(); err != nil {
		return nil, err
	}

	cache := loadMetadataCache()
	entries := make(map[string]cachedWallpaper)
	changed := false
	wallpapers := make(map[string]WallpaperData)

	workshopPath, _ := config.ResolvedPaths()
	if err := scanWallpaperDir(workshopPath, wallpapers, cache, entries, &changed); err != nil {
		return nil, err
	}

	// Built-in wallpapers never override a Workshop item with the same folder name.
	_ = scanWallpaperDir(BuiltInWallpaperDir(), wallpapers, cache, entries, &changed)

	if len(cache.Entries) != len(entries) {
		changed = true
	}
	if changed {
		cache.Entries = entries
		cache.save()
	}

	return wallpapers, nil
}

// BuiltInWallpaperDir returns the folder holding the wallpapers bundled with Wallpaper Engine.
func BuiltInWallpaperDir() string {
	_, wallpaperEnginePath := config.ResolvedPaths()
	if wallpaperEnginePath == "" {
		return ""
	}
	return filepath.Join(wallpaperEnginePath, "projects", "defaultprojects")
}

// ResolveWallpaperDir returns the folder of a wallpaper, checking Workshop first, then built-in.
func ResolveWallpaperDir(folderName string) string {
	workshopPath, _ := config.ResolvedPaths()
	workshopDir := filepath.Join(workshopPath, folderName)
	if isWallpaperDir(workshopDir) {
		return workshopDir
	}

	if builtInDir := BuiltInWallpaperDir(); builtInDir != "" {
		builtInItemDir := filepath.Join(builtInDir, folderName)
		if isWallpaperDir(builtInItemDir) {
			return builtInItemDir
		}
	}

	return workshopDir
}

// FolderSize returns the total size in bytes of every file in a wallpaper folder.
func FolderSize(folderName string) (int64, error) {
	if err := config.EnsureInitialized(); err != nil {
		return 0, err
	}
	return folderSizeOf(ResolveWallpaperDir(folderName))
}

func folderSizeOf(dir string) (int64, error) {
	var total int64
	err := filepath.WalkDir(dir, func(_ string, entry fs.DirEntry, walkErr error) error {
		if walkErr != nil {
			return walkErr
		}
		if entry.IsDir() {
			return nil
		}
		info, err := entry.Info()
		if err != nil {
			return err
		}
		total += info.Size()
		return nil
	})
	return total, err
}

func isWallpaperDir(dir string) bool {
	_, err := os.Stat(filepath.Join(dir, "project.json"))
	return err == nil
}

type scanFolder struct {
	name  string
	path  string
	entry os.DirEntry
}

type scanResult struct {
	wallpaper WallpaperData
	entry     cachedWallpaper
	ok        bool
	hit       bool
}

// scanWallpaperDir adds every wallpaper folder under basePath to wallpapers, skipping names already present.
func scanWallpaperDir(basePath string, wallpapers map[string]WallpaperData, cache *metadataCache, entries map[string]cachedWallpaper, changed *bool) error {
	if basePath == "" {
		return nil
	}

	if _, err := os.Stat(basePath); os.IsNotExist(err) {
		return nil
	}

	dirEntries, err := os.ReadDir(basePath)
	if err != nil {
		return err
	}

	folders := make([]scanFolder, 0, len(dirEntries))
	for _, entry := range dirEntries {
		if !entry.IsDir() {
			continue
		}

		folderName := entry.Name()
		if _, exists := wallpapers[folderName]; exists {
			continue
		}
		folders = append(folders, scanFolder{
			name:  folderName,
			path:  filepath.Join(basePath, folderName),
			entry: entry,
		})
	}

	results := make([]scanResult, len(folders))
	parallelFor(len(folders), func(index int) {
		results[index] = readWallpaper(folders[index], cache)
	})

	for index, folder := range folders {
		result := results[index]
		if !result.ok {
			continue
		}
		wallpapers[folder.name] = result.wallpaper
		entries[folder.path] = result.entry
		if !result.hit {
			*changed = true
		}
	}

	return nil
}

func readWallpaper(folder scanFolder, cache *metadataCache) scanResult {
	projectPath := filepath.Join(folder.path, "project.json")
	info, err := os.Stat(projectPath)
	if err != nil {
		return scanResult{}
	}

	if cached, ok := cache.Entries[folder.path]; ok &&
		cached.ProjectSize == info.Size() &&
		cached.ProjectModTime == info.ModTime().UnixNano() {
		projectData := cached.ProjectData
		return scanResult{
			wallpaper: WallpaperData{
				ProjectData: &projectData,
				PreviewPath: cached.PreviewPath,
				InstallDate: cached.InstallDate,
				FolderPath:  folder.path,
			},
			entry: cached,
			ok:    true,
			hit:   true,
		}
	}

	data, err := os.ReadFile(projectPath)
	if err != nil {
		return scanResult{}
	}

	var projectData WallpaperProjectData
	if err := json.Unmarshal(data, &projectData); err != nil {
		return scanResult{}
	}

	var previewPath string
	if projectData.Preview != "" {
		previewPath = fmt.Sprintf("wallpaper://%s", filepath.Join(folder.path, projectData.Preview))
	}

	var installDate int64
	if info, err := folder.entry.Info(); err == nil {
		if stat, ok := info.Sys().(*syscall.Stat_t); ok {
			installDate = stat.Ctim.Sec
		} else {
			installDate = info.ModTime().Unix()
		}
	}

	return scanResult{
		wallpaper: WallpaperData{
			ProjectData: &projectData,
			PreviewPath: previewPath,
			InstallDate: installDate,
			FolderPath:  folder.path,
		},
		entry: cachedWallpaper{
			ProjectSize:    info.Size(),
			ProjectModTime: info.ModTime().UnixNano(),
			ProjectData:    projectData,
			PreviewPath:    previewPath,
			InstallDate:    installDate,
		},
		ok: true,
	}
}

func GetWallpaperProjectData(folderName string) (map[string]interface{}, error) {
	if err := config.EnsureInitialized(); err != nil {
		return nil, err
	}

	projectJSONPath := filepath.Join(ResolveWallpaperDir(folderName), "project.json")
	data, err := os.ReadFile(projectJSONPath)
	if err != nil {
		return nil, err
	}

	var raw map[string]interface{}
	if err := json.Unmarshal(data, &raw); err != nil {
		return nil, err
	}

	properties := make(map[string]interface{})
	if general, ok := raw["general"].(map[string]interface{}); ok {
		if props, ok := general["properties"].(map[string]interface{}); ok {
			properties = props
		}
	} else if props, ok := raw["properties"].(map[string]interface{}); ok {
		properties = props
	}

	if scheme, ok := raw["schemecolor"].(string); ok {
		if _, exists := properties["schemecolor"]; !exists {
			properties["schemecolor"] = map[string]interface{}{
				"type":  "color",
				"text":  "Theme Color",
				"value": scheme,
				"order": -1,
			}
		}
	}
	return properties, nil
}

func GetWEConfigPath() (string, error) {
	if err := config.EnsureInitialized(); err != nil {
		return "", err
	}

	workshopPath, _ := config.ResolvedPaths()
	if workshopPath == "" {
		return "", fmt.Errorf("wallpaper path not initialized")
	}

	installPath := ""
	if strings.Contains(workshopPath, "steamapps/workshop/content/431960") {
		installPath = strings.Replace(workshopPath, "steamapps/workshop/content/431960", "steamapps/common/wallpaper_engine", 1)
	} else if strings.Contains(workshopPath, "steamapps\\\\workshop\\\\content\\\\431960") {
		installPath = strings.Replace(workshopPath, "steamapps\\\\workshop\\\\content\\\\431960", "steamapps\\\\common\\\\wallpaper_engine", 1)
	} else {
		return "", fmt.Errorf("could not determine wallpaper_engine installation path")
	}

	configPath := filepath.Join(installPath, "config.json")
	if _, err := os.Stat(configPath); os.IsNotExist(err) {
		return "", fmt.Errorf("Wallpaper Engine configuration not found. Please run Wallpaper Engine at least once to initialize it")
	}

	return configPath, nil
}
