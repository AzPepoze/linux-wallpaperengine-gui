package handlers

import (
	"encoding/json"
	"errors"
	"os"
	"testing"

	"linux-wallpaperengine-gui/src/backend/internal/api/models"
	"linux-wallpaperengine-gui/src/backend/internal/config"
	"linux-wallpaperengine-gui/src/backend/internal/core/settings"
	"linux-wallpaperengine-gui/src/backend/internal/testutil"
)

func TestMain(m *testing.M) {
	os.Exit(testutil.RunMain(m, config.InitPaths))
}

// ============================
// Helpers
// ============================

type fakeStore struct {
	stored  []byte
	applied int
	screens []string
}

func (store *fakeStore) read() (config.AppConfig, error) {
	var conf config.AppConfig
	err := json.Unmarshal(store.stored, &conf)
	return conf, err
}

func (store *fakeStore) write(conf config.AppConfig) error {
	data, err := json.Marshal(conf)
	store.stored = data
	return err
}

func (store *fakeStore) apply() error {
	store.applied++
	return nil
}

func newTestHandler(t *testing.T, conf config.AppConfig) (*Handler, *fakeStore) {
	t.Helper()
	data, err := json.Marshal(conf)
	if err != nil {
		t.Fatal(err)
	}
	store := &fakeStore{stored: data, screens: []string{"DP-1", "HDMI-1"}}
	deps := settings.Deps{
		Read:    store.read,
		Write:   store.write,
		Screens: func() ([]string, error) { return store.screens, nil },
		Apply:   store.apply,
	}
	updateTrayTitle = func(bool) {}
	return NewHandler(nil, nil, settings.NewService(deps), nil), store
}

func call(t *testing.T, handler *Handler, method string, params string) models.Response {
	t.Helper()
	return handler.HandleSettings(models.Request{ID: 7, Method: method, Params: json.RawMessage(params)})
}

func storedConfig(t *testing.T, store *fakeStore) config.AppConfig {
	t.Helper()
	conf, err := store.read()
	if err != nil {
		t.Fatal(err)
	}
	return conf
}

func stringPtr(value string) *string {
	return &value
}

// ============================
// Main logic tests
// ============================

func TestSetWallpaperOneScreen(t *testing.T) {
	conf := config.NewDefaultConfig()
	conf.Screens = []config.ScreenConfig{{Name: "DP-1", Wallpaper: stringPtr("old")}}
	handler, store := newTestHandler(t, conf)

	response := call(t, handler, "set-wallpaper", `{"id":"w1","screen":"DP-1"}`)

	if response.Error != "" {
		t.Fatalf("unexpected error: %s", response.Error)
	}
	got := storedConfig(t, store)
	if len(got.Screens) != 1 || *got.Screens[0].Wallpaper != "w1" {
		t.Fatalf("screens = %+v, want only DP-1 set to w1", got.Screens)
	}
	if got.GlobalWallpaper != nil {
		t.Fatalf("globalWallpaper = %v, want nil outside clone or span mode", *got.GlobalWallpaper)
	}
	if store.applied != 1 {
		t.Fatalf("applied = %d, want 1", store.applied)
	}
}

func TestSetWallpaperAllScreens(t *testing.T) {
	handler, store := newTestHandler(t, config.NewDefaultConfig())

	response := call(t, handler, "set-wallpaper", `{"id":"w2"}`)

	if response.Error != "" {
		t.Fatalf("unexpected error: %s", response.Error)
	}
	got := storedConfig(t, store)
	if len(got.Screens) != 2 {
		t.Fatalf("screens = %+v, want both connected screens", got.Screens)
	}
	for _, screen := range got.Screens {
		if screen.Wallpaper == nil || *screen.Wallpaper != "w2" {
			t.Fatalf("screen %s wallpaper = %v, want w2", screen.Name, screen.Wallpaper)
		}
	}
}

func TestSetWallpaperCloneModeSetsGlobal(t *testing.T) {
	conf := config.NewDefaultConfig()
	conf.CloneMode = true
	handler, store := newTestHandler(t, conf)

	call(t, handler, "set-wallpaper", `{"id":"w3","screen":"DP-1"}`)

	if got := storedConfig(t, store); got.GlobalWallpaper == nil || *got.GlobalWallpaper != "w3" {
		t.Fatalf("globalWallpaper = %v, want w3", got.GlobalWallpaper)
	}
}

func TestSetWallpaperNullClearsScreen(t *testing.T) {
	conf := config.NewDefaultConfig()
	conf.Screens = []config.ScreenConfig{{Name: "DP-1", Wallpaper: stringPtr("old")}}
	handler, store := newTestHandler(t, conf)

	call(t, handler, "set-wallpaper", `{"id":null,"screen":"DP-1"}`)

	if got := storedConfig(t, store); got.Screens[0].Wallpaper != nil {
		t.Fatalf("wallpaper = %v, want nil", *got.Screens[0].Wallpaper)
	}
}

func TestToggleCloneModeTurnsOffSpan(t *testing.T) {
	conf := config.NewDefaultConfig()
	conf.SpanMode = true
	handler, store := newTestHandler(t, conf)

	response := call(t, handler, "toggle-clone-mode", `{"enabled":true,"globalWallpaper":"w4"}`)

	if response.Error != "" {
		t.Fatalf("unexpected error: %s", response.Error)
	}
	got := storedConfig(t, store)
	if !got.CloneMode || got.SpanMode {
		t.Fatalf("cloneMode = %v, spanMode = %v, want clone on and span off", got.CloneMode, got.SpanMode)
	}
	if got.GlobalWallpaper == nil || *got.GlobalWallpaper != "w4" {
		t.Fatalf("globalWallpaper = %v, want w4", got.GlobalWallpaper)
	}
	if store.applied != 1 {
		t.Fatalf("applied = %d, want 1", store.applied)
	}
}

func TestToggleSpanModeTurnsOffClone(t *testing.T) {
	conf := config.NewDefaultConfig()
	conf.CloneMode = true
	conf.GlobalWallpaper = stringPtr("keep")
	handler, store := newTestHandler(t, conf)

	call(t, handler, "toggle-span-mode", `{"enabled":true}`)

	got := storedConfig(t, store)
	if got.CloneMode || !got.SpanMode {
		t.Fatalf("cloneMode = %v, spanMode = %v, want span on and clone off", got.CloneMode, got.SpanMode)
	}
	if got.GlobalWallpaper == nil || *got.GlobalWallpaper != "keep" {
		t.Fatalf("globalWallpaper = %v, want unchanged keep when absent from request", got.GlobalWallpaper)
	}
}

func TestToggleGlobalWallpaperNullClears(t *testing.T) {
	conf := config.NewDefaultConfig()
	conf.GlobalWallpaper = stringPtr("was-set")
	handler, store := newTestHandler(t, conf)

	call(t, handler, "toggle-clone-mode", `{"enabled":false,"globalWallpaper":null}`)

	if got := storedConfig(t, store); got.GlobalWallpaper != nil {
		t.Fatalf("globalWallpaper = %v, want nil after explicit null", *got.GlobalWallpaper)
	}
}

func TestClearAllWallpapers(t *testing.T) {
	conf := config.NewDefaultConfig()
	conf.Screens = []config.ScreenConfig{{Name: "DP-1", Wallpaper: stringPtr("a")}}
	handler, store := newTestHandler(t, conf)

	response := call(t, handler, "clear-all-wallpapers", ``)

	if response.Error != "" {
		t.Fatalf("unexpected error: %s", response.Error)
	}
	if got := storedConfig(t, store); len(got.Screens) != 0 {
		t.Fatalf("screens = %+v, want none", got.Screens)
	}
	if store.applied != 1 {
		t.Fatalf("applied = %d, want 1", store.applied)
	}
}

func TestSaveAndResetWallpaperProperties(t *testing.T) {
	conf := config.NewDefaultConfig()
	conf.WallpaperProperties = map[string]map[string]string{"w5": {"a": "1", "b": "2"}}
	handler, store := newTestHandler(t, conf)

	call(t, handler, "save-wallpaper-property", `{"id":"w5","key":"c","value":"3"}`)
	if got := storedConfig(t, store).WallpaperProperties["w5"]; got["c"] != "3" || got["a"] != "1" {
		t.Fatalf("after save = %v", got)
	}

	call(t, handler, "reset-wallpaper-property", `{"id":"w5","key":"a"}`)
	if got := storedConfig(t, store).WallpaperProperties["w5"]; len(got) != 2 || got["b"] != "2" {
		t.Fatalf("after reset property = %v", got)
	}

	call(t, handler, "reset-wallpaper-properties", `{"id":"w5"}`)
	if got := storedConfig(t, store).WallpaperProperties; len(got) != 0 {
		t.Fatalf("after reset all = %v, want none", got)
	}
}

func TestUpdateConfigDeepMerge(t *testing.T) {
	conf := config.NewDefaultConfig()
	conf.Language = "en"
	conf.WallpaperProperties = map[string]map[string]string{"a": {"x": "1", "y": "2"}}
	handler, store := newTestHandler(t, conf)

	response := call(t, handler, "update-config", `{"engineOptions":{"--fps":30},"wallpaperProperties":{"a":{"y":"3"}}}`)

	if response.Error != "" {
		t.Fatalf("unexpected error: %s", response.Error)
	}
	got := storedConfig(t, store)
	if got.EngineOptions["--fps"] != 30.0 {
		t.Fatalf("--fps = %v, want 30", got.EngineOptions["--fps"])
	}
	if got.EngineOptions["--volume"] != 100.0 {
		t.Fatalf("--volume = %v, want default 100", got.EngineOptions["--volume"])
	}
	if got.Language != "en" {
		t.Fatalf("language = %q, want unchanged en", got.Language)
	}
	if props := got.WallpaperProperties["a"]; props["x"] != "1" || props["y"] != "3" {
		t.Fatalf("wallpaperProperties[a] = %v, want x kept and y replaced", props)
	}
	if store.applied != 0 {
		t.Fatalf("applied = %d, want 0 because update-config does not apply", store.applied)
	}
}

func TestUpdateConfigRejectsNonObject(t *testing.T) {
	handler, _ := newTestHandler(t, config.NewDefaultConfig())

	response := call(t, handler, "update-config", `[1,2]`)

	if response.Error == "" {
		t.Fatal("expected an error for a non-object patch")
	}
}

func TestSettingsErrorIsReturned(t *testing.T) {
	deps := settings.Deps{
		Read:    func() (config.AppConfig, error) { return config.AppConfig{}, errors.New("disk gone") },
		Write:   func(config.AppConfig) error { return nil },
		Screens: func() ([]string, error) { return nil, nil },
		Apply:   func() error { return nil },
	}
	handler := NewHandler(nil, nil, settings.NewService(deps), nil)

	response := call(t, handler, "clear-all-wallpapers", ``)

	if response.Error != "disk gone" || response.Result != nil {
		t.Fatalf("response = %+v, want error disk gone and no result", response)
	}
}

func TestSuccessResponseShape(t *testing.T) {
	handler, _ := newTestHandler(t, config.NewDefaultConfig())

	response := call(t, handler, "clear-all-wallpapers", ``)

	if response.ID != 7 || response.Result == nil {
		t.Fatalf("response = %+v, want id 7 and a result", response)
	}
	if result := response.Result.(map[string]bool); !result["success"] {
		t.Fatalf("result = %v, want success true", result)
	}
}
