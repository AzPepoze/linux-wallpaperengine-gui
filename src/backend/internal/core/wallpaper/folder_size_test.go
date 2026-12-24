package wallpaper

import (
	"encoding/json"
	"os"
	"path/filepath"
	"testing"
)

func TestFolderSizeOfCountsEveryFileRecursively(t *testing.T) {
	dir := t.TempDir()
	if err := os.MkdirAll(filepath.Join(dir, "materials"), 0o755); err != nil {
		t.Fatal(err)
	}
	files := map[string]int{
		"project.json":          10,
		"scene.json":            20,
		"materials/texture.tex": 30,
	}
	for name, size := range files {
		if err := os.WriteFile(filepath.Join(dir, name), make([]byte, size), 0o644); err != nil {
			t.Fatal(err)
		}
	}

	got, err := folderSizeOf(dir)
	if err != nil {
		t.Fatalf("folderSizeOf returned error: %v", err)
	}
	if got != 60 {
		t.Fatalf("folderSizeOf = %d, want 60", got)
	}
}

func TestFolderSizeOfMissingFolderReturnsError(t *testing.T) {
	if _, err := folderSizeOf(filepath.Join(t.TempDir(), "missing")); err == nil {
		t.Fatal("folderSizeOf on a missing folder returned no error")
	}
}

func TestProjectDataAcceptsNumericAndStringVersion(t *testing.T) {
	cases := map[string]string{
		`{"version": 4}`:            "4",
		`{"version": "1.2"}`:        "1.2",
		`{"workshopid": 922746215}`: "",
	}
	for raw, wantVersion := range cases {
		var project WallpaperProjectData
		if err := json.Unmarshal([]byte(raw), &project); err != nil {
			t.Fatalf("Unmarshal(%s) returned error: %v", raw, err)
		}
		if string(project.Version) != wantVersion {
			t.Fatalf("Unmarshal(%s) version = %q, want %q", raw, project.Version, wantVersion)
		}
	}

	var project WallpaperProjectData
	if err := json.Unmarshal([]byte(`{"workshopid": 922746215}`), &project); err != nil {
		t.Fatalf("Unmarshal workshopid returned error: %v", err)
	}
	if project.WorkshopID != "922746215" {
		t.Fatalf("workshopid = %q, want 922746215", project.WorkshopID)
	}
}
