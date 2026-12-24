package wallpaper

import (
	"encoding/json"
	"errors"
	"fmt"
	"io/fs"
	"maps"
	"os"
	"path/filepath"
	"strings"
	"syscall"

	"linux-wallpaperengine-gui/src/backend/internal/config"
	"linux-wallpaperengine-gui/src/backend/internal/logger"
)

var errWallpaperNotFound = errors.New("wallpaper not found")

// wallpaperBatchSize caps how many wallpapers one ScanWallpapers batch carries.
const wallpaperBatchSize = 50

func GetWallpapers() (map[string]WallpaperData, error) {
	all := make(map[string]WallpaperData)
	err := ScanWallpapers(func(batch map[string]WallpaperData) error {
		maps.Copy(all, batch)
		return nil
	})
	if err != nil {
		return nil, err
	}
	return all, nil
}

// ScanWallpapers hands every wallpaper to emit in batches of up to wallpaperBatchSize.
// Cache hits go first, then folders read from disk. The metadata cache is saved at the end.
func ScanWallpapers(emit func(batch map[string]WallpaperData) error) error {
	if err := config.EnsureInitialized(); err != nil {
		return err
	}

	folders, err := listAllWallpaperFolders()
	if err != nil {
		return err
	}

	cache := loadMetadataCache()
	state := &scanState{entries: make(map[string]cachedWallpaper)}
	var misses []scanFolder
	var hits []scanResult
	for _, folder := range folders {
		if hit, ok := cachedResult(folder, cache); ok {
			hits = append(hits, hit)
		} else {
			misses = append(misses, folder)
		}
	}

	for start := 0; start < len(hits); start += wallpaperBatchSize {
		if err := state.emitResults(hits[start:min(start+wallpaperBatchSize, len(hits))], emit); err != nil {
			return err
		}
	}
	for start := 0; start < len(misses); start += wallpaperBatchSize {
		chunk := misses[start:min(start+wallpaperBatchSize, len(misses))]
		results := make([]scanResult, len(chunk))
		parallelFor(len(chunk), func(index int) {
			results[index] = readProject(chunk[index])
		})
		if err := state.emitResults(results, emit); err != nil {
			return err
		}
	}

	if len(cache.Entries) != len(state.entries) {
		state.changed = true
	}
	if state.changed {
		cache.Entries = state.entries
		cache.save()
	}
	return nil
}

// BuiltInWallpaperDir returns the folder holding the wallpapers bundled with Wallpaper Engine.
func BuiltInWallpaperDir() string {
	return projectsDir("defaultprojects")
}

// projectsDir returns a folder inside Wallpaper Engine's projects folder.
func projectsDir(name string) string {
	_, wallpaperEnginePath := config.ResolvedPaths()
	if wallpaperEnginePath == "" {
		return ""
	}
	return filepath.Join(wallpaperEnginePath, "projects", name)
}

// wallpaperRoots lists the folders that hold wallpapers. On equal folder names the earlier root wins.
func wallpaperRoots() []string {
	workshopPath, _ := config.ResolvedPaths()
	roots := []string{workshopPath, BuiltInWallpaperDir(), projectsDir("myprojects")}
	return append(roots, config.ResolvedExtraWallpaperPaths()...)
}

// ResolveWallpaperDir returns the folder of a wallpaper from the first root that has it.
func ResolveWallpaperDir(folderName string) string {
	for _, root := range wallpaperRoots() {
		if root == "" {
			continue
		}
		if dir := filepath.Join(root, folderName); isWallpaperDir(dir) {
			return dir
		}
	}

	workshopPath, _ := config.ResolvedPaths()
	return filepath.Join(workshopPath, folderName)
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

// scanFolder is a wallpaper folder whose project.json exists.
type scanFolder struct {
	name        string
	path        string
	entry       os.DirEntry
	projectInfo os.FileInfo
}

type scanResult struct {
	name      string
	path      string
	wallpaper WallpaperData
	entry     cachedWallpaper
	ok        bool
	hit       bool
}

// scanState collects what a scan writes back to the metadata cache.
type scanState struct {
	entries map[string]cachedWallpaper
	changed bool
}

func (state *scanState) emitResults(results []scanResult, emit func(map[string]WallpaperData) error) error {
	batch := make(map[string]WallpaperData, len(results))
	for _, result := range results {
		if !result.ok {
			continue
		}
		batch[result.name] = result.wallpaper
		state.entries[result.path] = result.entry
		if !result.hit {
			state.changed = true
		}
	}
	if len(batch) == 0 {
		return nil
	}
	return emit(batch)
}

// listWallpaperFolders returns the folders under basePath that hold a project.json and are not in skip.
func listWallpaperFolders(basePath string, skip map[string]bool) ([]scanFolder, error) {
	if basePath == "" {
		return nil, nil
	}
	if _, err := os.Stat(basePath); os.IsNotExist(err) {
		return nil, nil
	}

	dirEntries, err := os.ReadDir(basePath)
	if err != nil {
		return nil, err
	}

	folders := make([]scanFolder, 0, len(dirEntries))
	for _, entry := range dirEntries {
		if !entry.IsDir() || skip[entry.Name()] {
			continue
		}
		folderPath := filepath.Join(basePath, entry.Name())
		projectInfo, err := os.Stat(filepath.Join(folderPath, "project.json"))
		if err != nil {
			continue
		}
		folders = append(folders, scanFolder{name: entry.Name(), path: folderPath, entry: entry, projectInfo: projectInfo})
	}
	return folders, nil
}

// listAllWallpaperFolders lists every root. Only an unreadable Workshop folder is an error; other roots are skipped.
func listAllWallpaperFolders() ([]scanFolder, error) {
	var all []scanFolder
	seen := make(map[string]bool)
	for index, root := range wallpaperRoots() {
		folders, err := listWallpaperFolders(root, seen)
		if err != nil {
			if index == 0 {
				return nil, err
			}
			logger.Printf("Skipping wallpaper folder: %v", err)
			continue
		}
		for _, folder := range folders {
			seen[folder.name] = true
		}
		all = append(all, folders...)
	}
	return all, nil
}

// cachedResult returns the cached entry when project.json still has the size and mtime it was read with.
func cachedResult(folder scanFolder, cache *metadataCache) (scanResult, bool) {
	cached, ok := cache.Entries[folder.path]
	if !ok || cached.ProjectSize != folder.projectInfo.Size() || cached.ProjectModTime != folder.projectInfo.ModTime().UnixNano() {
		return scanResult{}, false
	}
	if cached.ProjectData.Type == "" {
		return scanResult{}, false
	}
	projectData := cached.ProjectData
	return scanResult{
		name: folder.name,
		path: folder.path,
		wallpaper: WallpaperData{
			ProjectData: &projectData,
			PreviewPath: cached.PreviewPath,
			InstallDate: cached.InstallDate,
			FolderPath:  folder.path,
		},
		entry: cached,
		ok:    true,
		hit:   true,
	}, true
}

// readProject parses a folder's project.json from disk.
func readProject(folder scanFolder) scanResult {
	data, err := os.ReadFile(filepath.Join(folder.path, "project.json"))
	if err != nil {
		return scanResult{}
	}

	var projectData WallpaperProjectData
	if err := json.Unmarshal(data, &projectData); err != nil {
		return scanResult{}
	}
	inheritBaseWallpaper(&projectData)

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
		name: folder.name,
		path: folder.path,
		wallpaper: WallpaperData{
			ProjectData: &projectData,
			PreviewPath: previewPath,
			InstallDate: installDate,
			FolderPath:  folder.path,
		},
		entry: cachedWallpaper{
			ProjectSize:    folder.projectInfo.Size(),
			ProjectModTime: folder.projectInfo.ModTime().UnixNano(),
			ProjectData:    projectData,
			PreviewPath:    previewPath,
			InstallDate:    installDate,
		},
		ok: true,
	}
}

// inheritBaseWallpaper gives a preset (a project with no type) the type and file of the wallpaper it depends on.
// Only one level is followed: the base's own dependency is not read.
func inheritBaseWallpaper(project *WallpaperProjectData) {
	if project.Type != "" || project.Dependency == "" {
		return
	}
	base, ok := readBaseProject(string(project.Dependency))
	if !ok {
		return
	}
	project.Type = base.Type
	project.File = base.File
}

// readBaseProject parses the project.json of an installed wallpaper by folder name.
func readBaseProject(folderName string) (WallpaperProjectData, bool) {
	var base WallpaperProjectData
	if !isFolderName(folderName) {
		return base, false
	}
	data, err := os.ReadFile(filepath.Join(ResolveWallpaperDir(folderName), "project.json"))
	if err != nil {
		return base, false
	}
	if err := json.Unmarshal(data, &base); err != nil {
		return base, false
	}
	return base, true
}

// LookupWallpaper reads one wallpaper by folder name, straight from disk.
func LookupWallpaper(folderName string) (WallpaperData, bool) {
	dir := ResolveWallpaperDir(folderName)
	projectInfo, err := os.Stat(filepath.Join(dir, "project.json"))
	if err != nil {
		return WallpaperData{}, false
	}
	dirInfo, err := os.Stat(dir)
	if err != nil {
		return WallpaperData{}, false
	}
	folder := scanFolder{name: folderName, path: dir, entry: fs.FileInfoToDirEntry(dirInfo), projectInfo: projectInfo}
	result := readProject(folder)
	return result.wallpaper, result.ok
}

// GetWallpaperDetails returns the full project.json object of one wallpaper folder.
func GetWallpaperDetails(folderName string) (map[string]interface{}, error) {
	if err := config.EnsureInitialized(); err != nil {
		return nil, err
	}
	if !isFolderName(folderName) {
		return nil, errWallpaperNotFound
	}

	data, err := os.ReadFile(filepath.Join(ResolveWallpaperDir(folderName), "project.json"))
	if os.IsNotExist(err) {
		return nil, errWallpaperNotFound
	}
	if err != nil {
		return nil, err
	}

	var raw map[string]interface{}
	if err := json.Unmarshal(data, &raw); err != nil {
		return nil, err
	}
	return raw, nil
}

// isFolderName rejects names that could leave the wallpaper folders.
func isFolderName(name string) bool {
	return name != "" && name != "." && name != ".." && !strings.ContainsAny(name, `/\`)
}

func GetWallpaperProjectData(folderName string) (map[string]interface{}, error) {
	raw, err := GetWallpaperDetails(folderName)
	if err != nil {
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
