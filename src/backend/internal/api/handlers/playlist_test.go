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

// callPlaylistHandler sends one playlist request to a fresh handler with no running cycles.
func callPlaylistHandler(t *testing.T, method string, params map[string]any) {
	t.Helper()
	data, err := json.Marshal(params)
	if err != nil {
		t.Fatal(err)
	}
	handler := NewHandler(nil, playlist.NewService(nil), nil, nil)
	response := handler.HandlePlaylist(models.Request{Method: method, Params: data})
	if response.Error != "" {
		t.Fatalf("%s: %s", method, response.Error)
	}
}

func updateInterval(t *testing.T, name string, minutes float64) {
	t.Helper()
	callPlaylistHandler(t, "update-playlist-interval", map[string]any{"playlistName": name, "intervalMinutes": minutes})
}

// setScreens replaces the screens list in the app config and keeps the rest.
func setScreens(t *testing.T, screens []config.ScreenConfig) {
	t.Helper()
	conf, err := config.ReadConfig()
	if err != nil {
		t.Fatal(err)
	}
	conf.Screens = screens
	if err := config.WriteConfig(conf); err != nil {
		t.Fatal(err)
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

func TestRenamePlaylistUpdatesConfigPlaylistAndScreens(t *testing.T) {
	setupPlaylistEnv(t)
	setScreens(t, []config.ScreenConfig{
		{Name: "DP-1", Playlist: "A", PlaylistInterval: 5},
		{Name: "DP-2", Playlist: "B", PlaylistInterval: 1},
	})

	callPlaylistHandler(t, "rename-playlist", map[string]any{"oldName": "A", "newName": "C"})

	conf, err := config.ReadConfig()
	if err != nil {
		t.Fatal(err)
	}
	if conf.Playlist != "C" {
		t.Errorf("config playlist = %q, want C", conf.Playlist)
	}
	if conf.Screens[0].Playlist != "C" || conf.Screens[0].PlaylistInterval != 5 {
		t.Errorf("DP-1 = %+v, want playlist C interval 5", conf.Screens[0])
	}
	if conf.Screens[1].Playlist != "B" || conf.Screens[1].PlaylistInterval != 1 {
		t.Errorf("DP-2 = %+v, want playlist B interval 1 unchanged", conf.Screens[1])
	}
}

func TestStopPlaylistClearsOnlyStoppedScreen(t *testing.T) {
	setupPlaylistEnv(t)
	setScreens(t, []config.ScreenConfig{
		{Name: "DP-1", Playlist: "A", PlaylistInterval: 5},
		{Name: "DP-2", Playlist: "B", PlaylistInterval: 1},
	})

	callPlaylistHandler(t, "stop-playlist", map[string]any{"screenName": "DP-1"})

	conf, err := config.ReadConfig()
	if err != nil {
		t.Fatal(err)
	}
	if conf.Screens[0].Playlist != "" || conf.Screens[0].PlaylistInterval != 0 {
		t.Errorf("stopped DP-1 = %+v, want playlist and interval cleared", conf.Screens[0])
	}
	if conf.Screens[1].Playlist != "B" || conf.Screens[1].PlaylistInterval != 1 {
		t.Errorf("DP-2 = %+v, want playlist B interval 1 unchanged", conf.Screens[1])
	}
	if conf.Playlist != "A" {
		t.Errorf("top-level playlist = %q, want A unchanged", conf.Playlist)
	}
}

func TestStopGlobalPlaylistClearsEveryScreen(t *testing.T) {
	setupPlaylistEnv(t)
	setScreens(t, []config.ScreenConfig{
		{Name: "DP-1", Playlist: "A", PlaylistInterval: 5},
		{Name: "DP-2", Playlist: "B", PlaylistInterval: 1},
	})

	callPlaylistHandler(t, "stop-playlist", map[string]any{"screenName": "Global"})

	conf, err := config.ReadConfig()
	if err != nil {
		t.Fatal(err)
	}
	for _, screen := range conf.Screens {
		if screen.Playlist != "" || screen.PlaylistInterval != 0 {
			t.Errorf("screen %s = %+v, want playlist and interval cleared", screen.Name, screen)
		}
	}
}
