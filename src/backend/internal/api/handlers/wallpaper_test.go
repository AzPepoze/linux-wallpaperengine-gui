package handlers

import (
	"bytes"
	"encoding/json"
	"fmt"
	"os"
	"path/filepath"
	"testing"

	"linux-wallpaperengine-gui/src/backend/internal/api/models"
	"linux-wallpaperengine-gui/src/backend/internal/config"
	"linux-wallpaperengine-gui/src/backend/internal/core/wallpaper"
	"linux-wallpaperengine-gui/src/backend/internal/platform/engine"
	"linux-wallpaperengine-gui/src/backend/internal/platform/process"
)

// ============================
// Helpers
// ============================

// useWorkshopDir points the config at workshopDir for the rest of the test.
func useWorkshopDir(t *testing.T, workshopDir string) {
	t.Helper()
	base := t.TempDir()
	engineDir := filepath.Join(base, "engine")
	if err := os.MkdirAll(engineDir, 0o755); err != nil {
		t.Fatal(err)
	}
	oldConfigPath := config.ConfigPath
	oldWorkshopPath := config.WorkshopPath
	oldWallpaperEnginePath := config.WallpaperEnginePath
	config.ConfigPath = filepath.Join(base, "config", "config.json")
	if err := os.MkdirAll(filepath.Dir(config.ConfigPath), 0o755); err != nil {
		t.Fatal(err)
	}

	conf := config.NewDefaultConfig()
	conf.WorkshopDir = workshopDir
	conf.WallpaperEngineDir = engineDir
	conf.CustomExecutableLocation = filepath.Join(base, "missing-engine")
	data, err := json.Marshal(conf)
	if err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(config.ConfigPath, data, 0o644); err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() {
		config.ConfigPath = oldConfigPath
		config.WorkshopPath = oldWorkshopPath
		config.WallpaperEnginePath = oldWallpaperEnginePath
	})
}

func writeProject(t *testing.T, workshopDir, folderName, project string) {
	t.Helper()
	folderPath := filepath.Join(workshopDir, folderName)
	if err := os.MkdirAll(folderPath, 0o755); err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(filepath.Join(folderPath, "project.json"), []byte(project), 0o644); err != nil {
		t.Fatal(err)
	}
}

func newWallpaperTestHandler() *Handler {
	return NewHandler(wallpaper.NewService(process.NewManager()), nil, nil, nil)
}

// streamedList is what one load-wallpapers call produced: the reply and every wallpapers-batch event.
type streamedList struct {
	result  map[string]interface{}
	batches []wallpaperBatch
}

func runLoadWallpapers(t *testing.T, handler *Handler) streamedList {
	t.Helper()
	request := models.Request{ID: 1, Method: "load-wallpapers", Params: json.RawMessage(`{}`)}
	response := handler.HandleIPC(request, nil)
	if response.Error != "" {
		t.Fatalf("load-wallpapers error: %s", response.Error)
	}
	if response.AfterSend == nil {
		t.Fatal("load-wallpapers has no stream")
	}
	var out bytes.Buffer
	encoder := models.NewSyncEncoder(&out)
	if err := encoder.Encode(response); err != nil {
		t.Fatal(err)
	}
	response.AfterSend(encoder)

	result, ok := response.Result.(map[string]interface{})
	if !ok {
		t.Fatalf("result is %T, want map", response.Result)
	}
	decoder := json.NewDecoder(&out)
	var reply struct {
		ID int `json:"id"`
	}
	if err := decoder.Decode(&reply); err != nil {
		t.Fatal(err)
	}
	streamed := streamedList{result: result}
	for decoder.More() {
		var event struct {
			Method string         `json:"method"`
			Params wallpaperBatch `json:"params"`
		}
		if err := decoder.Decode(&event); err != nil {
			t.Fatal(err)
		}
		if event.Method != "wallpapers-batch" {
			t.Fatalf("event method %q, want wallpapers-batch", event.Method)
		}
		streamed.batches = append(streamed.batches, event.Params)
	}
	return streamed
}

// ============================
// Tests
// ============================

func TestLoadWallpapersStreamsBatchesOfAtMostFifty(t *testing.T) {
	workshopDir := t.TempDir()
	const count = 120
	for index := range count {
		writeProject(t, workshopDir, fmt.Sprintf("wp-%03d", index),
			fmt.Sprintf(`{"title":"Item %03d","file":"scene.pkg","type":"Scene","preview":"p.png","general":{"properties":{"big":{"value":"x"}}}}`, index))
	}
	useWorkshopDir(t, workshopDir)
	handler := newWallpaperTestHandler()

	streamed := runLoadWallpapers(t, handler)
	handler.wallpaperService.WaitForApplies()

	if wallpapers, ok := streamed.result["wallpapers"].(map[string]interface{}); !ok || len(wallpapers) != 0 {
		t.Fatalf("reply wallpapers = %#v, want empty object", streamed.result["wallpapers"])
	}
	if _, ok := streamed.result["streamId"].(int64); !ok {
		t.Fatalf("reply streamId = %#v, want int64", streamed.result["streamId"])
	}

	union := make(map[string]bool)
	for index, batch := range streamed.batches {
		if len(batch.Wallpapers) > 50 {
			t.Fatalf("batch %d has %d wallpapers, want <= 50", index, len(batch.Wallpapers))
		}
		if batch.StreamID != streamed.result["streamId"].(int64) {
			t.Fatalf("batch %d streamId %d, want %d", index, batch.StreamID, streamed.result["streamId"])
		}
		isLast := index == len(streamed.batches)-1
		if batch.Done != isLast {
			t.Fatalf("batch %d done=%v, want %v", index, batch.Done, isLast)
		}
		for folderName, item := range batch.Wallpapers {
			if union[folderName] {
				t.Fatalf("wallpaper %s sent twice", folderName)
			}
			union[folderName] = true
			assertListKeys(t, folderName, item.ProjectData)
		}
	}
	if len(union) != count {
		t.Fatalf("streamed %d wallpapers, want %d", len(union), count)
	}
	if got := len(streamed.batches); got != 4 {
		t.Fatalf("got %d events, want 3 data batches plus done", got)
	}
	if streamed.batches[len(streamed.batches)-1].Wallpapers == nil {
		t.Fatal("done event wallpapers is nil, want an empty object")
	}
}

func assertListKeys(t *testing.T, folderName string, projectData map[string]interface{}) {
	t.Helper()
	allowed := make(map[string]bool)
	for _, key := range wallpaper.ListProjectKeys {
		allowed[key] = true
	}
	for key := range projectData {
		if !allowed[key] {
			t.Fatalf("%s projectData has key %q, which the list does not keep", folderName, key)
		}
	}
	if projectData["title"] == nil {
		t.Fatalf("%s projectData lost title", folderName)
	}
}

func TestLoadWallpapersStreamIDIncrementsPerCall(t *testing.T) {
	workshopDir := t.TempDir()
	writeProject(t, workshopDir, "solo", `{"title":"Solo","file":"scene.pkg"}`)
	useWorkshopDir(t, workshopDir)
	handler := newWallpaperTestHandler()

	first := runLoadWallpapers(t, handler).result["streamId"].(int64)
	second := runLoadWallpapers(t, handler).result["streamId"].(int64)
	handler.wallpaperService.WaitForApplies()
	if second != first+1 {
		t.Fatalf("second streamId %d, want %d", second, first+1)
	}
}

func TestGetWallpaperDetailsReturnsFullProjectOrNotFound(t *testing.T) {
	workshopDir := t.TempDir()
	writeProject(t, workshopDir, "full", `{"title":"Full","file":"scene.pkg","general":{"properties":{"big":{"value":"x"}}}}`)
	useWorkshopDir(t, workshopDir)
	handler := newWallpaperTestHandler()

	found := handler.HandleIPC(models.Request{ID: 2, Method: "get-wallpaper-details", Params: json.RawMessage(`{"id":"full"}`)}, nil)
	if found.Error != "" {
		t.Fatalf("details error: %s", found.Error)
	}
	projectData, ok := found.Result.(map[string]interface{})["projectData"].(map[string]interface{})
	if !ok {
		t.Fatalf("projectData is %T, want object", found.Result)
	}
	if _, ok := projectData["general"]; !ok {
		t.Fatalf("details dropped general: %v", projectData)
	}

	for _, id := range []string{"missing", "..", "../full"} {
		params := json.RawMessage(fmt.Sprintf(`{"id":%q}`, id))
		missing := handler.HandleIPC(models.Request{ID: 3, Method: "get-wallpaper-details", Params: params}, nil)
		if missing.Error != "wallpaper not found" {
			t.Fatalf("id %q error %q, want wallpaper not found", id, missing.Error)
		}
	}
}

func TestGetEngineInfoReportsImplementationAndPath(t *testing.T) {
	base := t.TempDir()
	azpepozeEngine := filepath.Join(base, "azpepoze-engine")
	azpepozeBody := `#!/bin/sh
[ "$1" = --version ] && echo 'linux-wallpaperengine 1.0.0 (azpepoze)'
`
	if err := os.WriteFile(azpepozeEngine, []byte(azpepozeBody), 0o755); err != nil {
		t.Fatal(err)
	}

	tests := []struct {
		name       string
		customPath string
		wantImpl   string
		wantPath   string
	}{
		{name: "azpepoze build", customPath: azpepozeEngine, wantImpl: "azpepoze", wantPath: azpepozeEngine},
		{name: "executable not found", customPath: filepath.Join(base, "missing-engine"), wantImpl: "", wantPath: ""},
	}
	for _, test := range tests {
		t.Run(test.name, func(t *testing.T) {
			oldConfigPath := config.ConfigPath
			t.Cleanup(func() { config.ConfigPath = oldConfigPath })
			config.ConfigPath = filepath.Join(t.TempDir(), "config.json")
			conf := config.NewDefaultConfig()
			conf.CustomExecutableLocation = test.customPath
			data, err := json.Marshal(conf)
			if err != nil {
				t.Fatal(err)
			}
			if err := os.WriteFile(config.ConfigPath, data, 0o644); err != nil {
				t.Fatal(err)
			}

			handler := newWallpaperTestHandler()
			response := handler.HandleIPC(models.Request{ID: 4, Method: "get-engine-info"}, nil)
			if response.Error != "" {
				t.Fatalf("get-engine-info error: %s", response.Error)
			}
			result, ok := response.Result.(map[string]string)
			if !ok {
				t.Fatalf("result is %T, want map[string]string", response.Result)
			}
			if result["implementation"] != test.wantImpl || result["path"] != test.wantPath {
				t.Fatalf("get-engine-info = %v, want implementation %q path %q", result, test.wantImpl, test.wantPath)
			}
		})
	}
}

func TestGetEngineOptionsReturnsGroupsOfEngineInUse(t *testing.T) {
	base := t.TempDir()
	oldConfigPath := config.ConfigPath
	t.Cleanup(func() { config.ConfigPath = oldConfigPath })
	config.ConfigPath = filepath.Join(t.TempDir(), "config.json")
	conf := config.NewDefaultConfig()
	conf.CustomExecutableLocation = filepath.Join(base, "missing-engine")
	data, err := json.Marshal(conf)
	if err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(config.ConfigPath, data, 0o644); err != nil {
		t.Fatal(err)
	}

	handler := newWallpaperTestHandler()
	response := handler.HandleIPC(models.Request{ID: 5, Method: "get-engine-options"}, nil)
	if response.Error != "" {
		t.Fatalf("get-engine-options error: %s", response.Error)
	}
	result, ok := response.Result.(map[string]interface{})
	if !ok {
		t.Fatalf("result is %T, want map[string]interface{}", response.Result)
	}
	if result["success"] != true {
		t.Fatalf("success = %v, want true", result["success"])
	}
	groups, ok := result["groups"].([]engine.OptionGroup)
	if !ok {
		t.Fatalf("groups is %T, want []engine.OptionGroup", result["groups"])
	}
	if len(groups) == 0 || groups[0].ID != "graphics" {
		t.Fatalf("groups = %+v, want the built-in list starting with graphics", groups)
	}
}
