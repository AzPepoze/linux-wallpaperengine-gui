package playlist

import "testing"

func TestWallpaperIDFromItem(t *testing.T) {
	cases := map[string]string{
		"Z:/steamapps/workshop/content/431960/123/scene.pkg":      "123",
		"Z:/steamapps/workshop/content/431960/123/web/index.html": "123",
		`C:\wallpaper_engine\projects\defaultprojects\sky\a.mp4`:  "sky",
		"Z:/wallpaper_engine/projects/myprojects/mine/scene.json": "mine",
		"Z:/media/wallpapers/forest/scene.json":                   "forest",
		"scene.json":                                              "",
	}
	for item, want := range cases {
		if got := wallpaperIDFromItem(item); got != want {
			t.Errorf("wallpaperIDFromItem(%q) = %q, want %q", item, got, want)
		}
	}
}
