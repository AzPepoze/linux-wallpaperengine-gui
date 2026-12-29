package settings

import (
	"reflect"
	"testing"

	"linux-wallpaperengine-gui/src/backend/internal/config"
)

func TestMergeConfigPatchesEngineOptionsWithNulls(t *testing.T) {
	current := config.NewDefaultConfig()
	patch := map[string]any{
		"engineOptions": map[string]any{"--volume": nil, "--fps": 30.0},
	}

	merged, err := mergeConfig(current, patch)
	if err != nil {
		t.Fatal(err)
	}
	want := map[string]any{"--fps": 30.0, "--volume": nil, "--layer": "bottom"}
	if !reflect.DeepEqual(merged.EngineOptions, want) {
		t.Fatalf("EngineOptions = %#v, want %#v", merged.EngineOptions, want)
	}
}
