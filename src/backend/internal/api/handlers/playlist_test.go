package handlers

import (
	"encoding/json"
	"os"
	"path/filepath"
	"testing"

	"linux-wallpaperengine-gui/src/backend/internal/api/models"
	"linux-wallpaperengine-gui/src/backend/internal/config"
	"linux-wallpaperengine-gui/src/backend/internal/core/playlist"
)

// ============================
// Helpers
// ============================

// setupPlaylistEnv writes an app config that plays "A" at 5 minutes and a
// Wallpaper Engine config holding playlists "A" and "B".
func setupPlaylistEnv(t *testing.T) {
	t.Helper()
	base := t.TempDir()
	engineDir := filepath.Join(base, "steamapps", "common", "wallpaper_engine")
	workshopDir := filepath.Join(base, "steamapps", "workshop", "content", "431960")
	if err := os.MkdirAll(engineDir, 0o755); err != nil {
		t.Fatal(err)
	}
	if err := os.MkdirAll(workshopDir, 0o755); err != nil {
		t.Fatal(err)
	}

	weConfig := map[string]any{
		"steamuser": map[string]any{
			"general": map[string]any{
				"playlists": []any{
					map[string]any{"name": "A", "items": []string{}, "settings": map[string]any{"delay": 300}},
					map[string]any{"name": "B", "items": []string{}, "settings": map[string]any{"delay": 60}},
				},
			},
		},
	}
	weData, err := json.Marshal(weConfig)
	if err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(filepath.Join(engineDir, "config.json"), weData, 0o644); err != nil {
		t.Fatal(err)
	}

	appConfig := config.NewDefaultConfig()
	appConfig.WallpaperEngineDir = engineDir
	appConfig.WorkshopDir = workshopDir
	appConfig.Playlist = "A"
	appConfig.PlaylistInterval = 5
	appData, err := json.Marshal(appConfig)
	if err != nil {
		t.Fatal(err)
	}
	if err := os.MkdirAll(filepath.Dir(config.ConfigPath), 0o755); err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(config.ConfigPath, appData, 0o644); err != nil {
		t.Fatal(err)
	}
}

func savedDelay(t *testing.T, name string) int {
	t.Helper()
	playlists, err := playlist.GetPlaylists()
	if err != nil {
		t.Fatal(err)
	}
	for _, entry := range playlists {
		if entry.Name == name {
			return entry.Settings.Delay
		}
	}
	t.Fatalf("playlist %s not found", name)
	return 0
}

func updateInterval(t *testing.T, name string, minutes float64) {
	t.Helper()
	params, err := json.Marshal(map[string]any{"playlistName": name, "intervalMinutes": minutes})
	if err != nil {
		t.Fatal(err)
	}
	handler := NewHandler(nil, playlist.NewService(nil), nil, nil)
	response := handler.HandlePlaylist(models.Request{Method: "update-playlist-interval", Params: params})
	if response.Error != "" {
		t.Fatalf("update-playlist-interval %s: %s", name, response.Error)
	}
}

// ============================
// Tests
// ============================

func TestUpdatePlaylistIntervalOnlyChangesAppIntervalForPlayingPlaylist(t *testing.T) {
	setupPlaylistEnv(t)

	updateInterval(t, "B", 20)
	if got := savedDelay(t, "B"); got != 1200 {
		t.Errorf("playlist B saved delay = %d seconds, want 1200", got)
	}
	conf, err := config.ReadConfig()
	if err != nil {
		t.Fatal(err)
	}
	if conf.PlaylistInterval != 5 {
		t.Errorf("after updating B (not playing) PlaylistInterval = %v, want 5", conf.PlaylistInterval)
	}

	updateInterval(t, "A", 20)
	conf, err = config.ReadConfig()
	if err != nil {
		t.Fatal(err)
	}
	if conf.PlaylistInterval != 20 {
		t.Errorf("after updating A (playing) PlaylistInterval = %v, want 20", conf.PlaylistInterval)
	}
}
