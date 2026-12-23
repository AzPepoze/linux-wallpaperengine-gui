package wallpaper

import (
	"path/filepath"
	"testing"
)

// ============================
// Helpers
// ============================

func scanListedProject(t *testing.T, folderName string) *WallpaperProjectData {
	t.Helper()
	wallpapers, err := GetWallpapers()
	if err != nil {
		t.Fatal(err)
	}
	found, ok := wallpapers[folderName]
	if !ok {
		t.Fatalf("%s is not listed", folderName)
	}
	return found.ProjectData
}

const sceneBaseProject = `{"title":"Base","preview":"preview.png","file":"scene.pkg","type":"Scene"}`

// ============================
// Tests
// ============================

func TestPresetInheritsBaseTypeAndFile(t *testing.T) {
	dir := t.TempDir()
	writeTestProject(t, dir, "base", sceneBaseProject)
	presetDir := writeTestProject(t, dir, "preset", `{"title":"Preset","preview":"preview.png","dependency":"base","preset":{}}`)
	setupWallpaperEnv(t, dir)

	wallpapers, err := GetWallpapers()
	if err != nil {
		t.Fatal(err)
	}
	preset := wallpapers["preset"]
	if preset.ProjectData == nil {
		t.Fatal("preset is not listed")
	}
	if preset.ProjectData.Type != "Scene" {
		t.Errorf("type = %q, want Scene", preset.ProjectData.Type)
	}
	if preset.ProjectData.File != "scene.pkg" {
		t.Errorf("file = %q, want scene.pkg", preset.ProjectData.File)
	}
	if preset.ProjectData.Title != "Preset" {
		t.Errorf("title = %q, want Preset", preset.ProjectData.Title)
	}
	if preset.FolderPath != presetDir {
		t.Errorf("folder path = %q, want %q", preset.FolderPath, presetDir)
	}
}

func TestPresetNumericDependencyInheritsBase(t *testing.T) {
	dir := t.TempDir()
	writeTestProject(t, dir, "12345", sceneBaseProject)
	writeTestProject(t, dir, "preset", `{"title":"Preset","preview":"preview.png","dependency":12345,"preset":{}}`)
	setupWallpaperEnv(t, dir)

	project := scanListedProject(t, "preset")
	if project.Type != "Scene" {
		t.Errorf("type = %q, want Scene", project.Type)
	}
}

func TestPresetWithMissingBaseIsListedUntilBaseInstalls(t *testing.T) {
	dir := t.TempDir()
	writeTestProject(t, dir, "preset", `{"title":"Preset","preview":"preview.png","dependency":"later","preset":{}}`)
	setupWallpaperEnv(t, dir)

	if got := scanListedProject(t, "preset").Type; got != "" {
		t.Fatalf("type without base = %q, want empty", got)
	}

	writeTestProject(t, dir, "later", sceneBaseProject)
	if got := scanListedProject(t, "preset").Type; got != "Scene" {
		t.Fatalf("type after base installed = %q, want Scene", got)
	}
}

func TestPresetDependencyOutsideRootIsNotFollowed(t *testing.T) {
	dir := t.TempDir()
	wallpaperDir := filepath.Join(dir, "wallpapers")
	writeTestProject(t, dir, "x", sceneBaseProject)
	writeTestProject(t, wallpaperDir, "preset", `{"title":"Preset","preview":"preview.png","dependency":"../x","preset":{}}`)
	setupWallpaperEnv(t, wallpaperDir)

	if got := scanListedProject(t, "preset").Type; got != "" {
		t.Fatalf("type = %q, want empty for ../x", got)
	}
}

func TestPresetWithBadDependencyValueIsListed(t *testing.T) {
	dir := t.TempDir()
	writeTestProject(t, dir, "preset", `{"title":"Preset","preview":"preview.png","dependency":{"nested":true},"preset":{}}`)
	setupWallpaperEnv(t, dir)

	project := scanListedProject(t, "preset")
	if project.Title != "Preset" {
		t.Errorf("title = %q, want Preset", project.Title)
	}
	if project.Type != "" {
		t.Errorf("type = %q, want empty", project.Type)
	}
}

func TestPresetDoesNotFollowBasePreset(t *testing.T) {
	dir := t.TempDir()
	writeTestProject(t, dir, "root", sceneBaseProject)
	writeTestProject(t, dir, "middle", `{"title":"Middle","preview":"preview.png","dependency":"root","preset":{}}`)
	writeTestProject(t, dir, "top", `{"title":"Top","preview":"preview.png","dependency":"middle","preset":{}}`)
	setupWallpaperEnv(t, dir)

	if got := scanListedProject(t, "top").Type; got != "" {
		t.Fatalf("type = %q, want empty (base is a preset, not followed)", got)
	}
}
