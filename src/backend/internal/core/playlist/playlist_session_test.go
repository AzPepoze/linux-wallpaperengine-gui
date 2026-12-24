package playlist

import (
	"reflect"
	"testing"

	"linux-wallpaperengine-gui/src/backend/internal/config"
)

// ============================
// Helpers
// ============================

func sessionFor(name string, wallpapers []string) *Session {
	return &Session{
		Playlist:   &Playlist{Name: name},
		Wallpapers: wallpapers,
	}
}

// ============================
// Tests
// ============================

func TestScreensToResume(t *testing.T) {
	cases := []struct {
		name   string
		config config.AppConfig
		want   []string
	}{
		{
			name: "no top-level playlist resumes nothing",
			config: config.AppConfig{
				Screens: []config.ScreenConfig{{Name: "DP-1", Playlist: "A"}},
			},
			want: nil,
		},
		{
			name: "clone mode resumes Global only",
			config: config.AppConfig{
				Playlist:  "A",
				CloneMode: true,
				Screens:   []config.ScreenConfig{{Name: "DP-1", Playlist: "A"}, {Name: "DP-2", Playlist: "B"}},
			},
			want: []string{"Global"},
		},
		{
			name: "resumes only screens with a playlist",
			config: config.AppConfig{
				Playlist: "A",
				Screens:  []config.ScreenConfig{{Name: "DP-1", Playlist: "A"}, {Name: "DP-2"}},
			},
			want: []string{"DP-1"},
		},
		{
			name: "no screen with a playlist resumes nothing",
			config: config.AppConfig{
				Playlist: "A",
				Screens:  []config.ScreenConfig{{Name: "DP-1"}},
			},
			want: nil,
		},
	}
	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			if got := ScreensToResume(tc.config); !reflect.DeepEqual(got, tc.want) {
				t.Errorf("ScreensToResume() = %v, want %v", got, tc.want)
			}
		})
	}
}

func TestUpdateSessionItemsChangesOnlyMatchingSession(t *testing.T) {
	service := NewService(nil)
	playing := sessionFor("P1", []string{"111"})
	other := sessionFor("P2", []string{"222"})
	randomAll := sessionFor("Random All", []string{"333"})
	service.activePlaylistSessions = map[string]*Session{"DP-1": playing, "DP-2": other, "DP-3": randomAll}

	items := []string{"Z:/steamapps/workshop/content/431960/444/scene.pkg"}
	service.UpdateSessionItems("P1", items)

	if !reflect.DeepEqual(playing.Wallpapers, []string{"444"}) {
		t.Errorf("matching session Wallpapers = %v, want [444]", playing.Wallpapers)
	}
	if !reflect.DeepEqual(playing.Playlist.Items, items) {
		t.Errorf("matching session Items = %v, want %v", playing.Playlist.Items, items)
	}
	if !reflect.DeepEqual(other.Wallpapers, []string{"222"}) {
		t.Errorf("other playlist session Wallpapers = %v, want [222]", other.Wallpapers)
	}

	service.UpdateSessionItems("Random All", items)
	if !reflect.DeepEqual(randomAll.Wallpapers, []string{"333"}) {
		t.Errorf("Random All Wallpapers = %v, want [333]", randomAll.Wallpapers)
	}
	if randomAll.Playlist.Items != nil {
		t.Errorf("Random All Items = %v, want nil", randomAll.Playlist.Items)
	}
}

func TestRenameSessionsChangesOnlyMatchingSession(t *testing.T) {
	service := NewService(nil)
	playing := sessionFor("P1", nil)
	other := sessionFor("P2", nil)
	randomAll := sessionFor("Random All", nil)
	service.activePlaylistSessions = map[string]*Session{"DP-1": playing, "DP-2": other, "DP-3": randomAll}

	service.RenameSessions("P1", "P3")
	if playing.Playlist.Name != "P3" {
		t.Errorf("renamed session name = %q, want P3", playing.Playlist.Name)
	}
	if other.Playlist.Name != "P2" {
		t.Errorf("other session name = %q, want P2", other.Playlist.Name)
	}

	service.RenameSessions("Random All", "Renamed")
	if randomAll.Playlist.Name != "Random All" {
		t.Errorf("Random All session name = %q, want unchanged", randomAll.Playlist.Name)
	}
}
