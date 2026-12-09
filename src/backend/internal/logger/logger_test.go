package logger

import "testing"

func nextEntry(t *testing.T, ch chan LogEntry) LogEntry {
	t.Helper()
	select {
	case entry := <-ch:
		return entry
	default:
		t.Fatal("no log entry broadcast")
		return LogEntry{}
	}
}

func TestBroadcastCarriesCategoryAndLevel(t *testing.T) {
	ch := Subscribe()

	Printf("Received: get-playlists")
	entry := nextEntry(t, ch)
	if entry.Type != "backend" || entry.Category != "Backend" || entry.Level != "info" {
		t.Fatalf("Printf entry = %+v, want backend/Backend/info", entry)
	}

	FrontendLog("hello from ui")
	entry = nextEntry(t, ch)
	if entry.Type != "frontend" || entry.Category != "Frontend" || entry.Level != "info" {
		t.Fatalf("FrontendLog entry = %+v, want frontend/Frontend/info", entry)
	}

	QtLog("qt ui line")
	entry = nextEntry(t, ch)
	if entry.Type != "qt" || entry.Category != "UI" || entry.Level != "info" {
		t.Fatalf("QtLog entry = %+v, want qt/UI/info", entry)
	}

	WallpaperLog("DP-1", "scene started")
	entry = nextEntry(t, ch)
	if entry.Type != "wallpaper" || entry.Category != "Wallpaper" || entry.Level != "info" {
		t.Fatalf("WallpaperLog entry = %+v, want wallpaper/Wallpaper/info", entry)
	}
}
