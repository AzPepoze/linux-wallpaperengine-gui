package launcher

import (
	"os"
	"path/filepath"
	"testing"

	"linux-wallpaperengine-gui/src/backend/internal/config"
	"linux-wallpaperengine-gui/src/backend/internal/platform/requirements"
	"linux-wallpaperengine-gui/src/backend/internal/testutil"
)

func TestMain(m *testing.M) {
	os.Exit(testutil.RunMain(m, config.InitPaths))
}

func writeFakeQtBinary(t *testing.T) string {
	t.Helper()
	path := filepath.Join(t.TempDir(), qtBinaryName)
	if err := os.WriteFile(path, []byte("fake qt binary\n"), 0755); err != nil {
		t.Fatal(err)
	}
	return path
}

func TestLaunchPlanQtPresent(t *testing.T) {
	binaryPath := writeFakeQtBinary(t)
	qt := target{name: binaryPath}

	blocker := qtBlockerWith(qt.name, nil)
	launch, reason := launchPlan(qt, blocker)
	if blocker != "" || reason != "" {
		t.Fatalf("present Qt: blocker=%q reason=%q, want both empty", blocker, reason)
	}
	if launch.name != binaryPath {
		t.Fatalf("present Qt: launch.name=%q, want %q", launch.name, binaryPath)
	}
}

func TestLaunchPlanQtMissing(t *testing.T) {
	binaryPath := filepath.Join(t.TempDir(), "missing", qtBinaryName)
	qt := target{name: binaryPath}

	blocker := qtBlockerWith(qt.name, nil)
	wantBlocker := "Qt UI binary not found at " + binaryPath
	launch, reason := launchPlan(qt, blocker)
	if blocker != wantBlocker || reason != wantBlocker {
		t.Fatalf("missing Qt: blocker=%q reason=%q, want %q", blocker, reason, wantBlocker)
	}
	if launch.name != "" {
		t.Fatalf("missing Qt: launch.name=%q, want no launch (empty)", launch.name)
	}
}

func TestLaunchPlanQtTooOld(t *testing.T) {
	binaryPath := writeFakeQtBinary(t)
	qt := target{name: binaryPath}
	problems := []requirements.Problem{{
		Kind:    requirements.KindQt,
		Message: "Qt 6.4.2 found, 6.5 or newer needed",
	}}

	blocker := qtBlockerWith(qt.name, problems)
	wantBlocker := "Qt 6.4.2 found, 6.5 or newer needed"
	launch, reason := launchPlan(qt, blocker)
	if blocker != wantBlocker || reason != wantBlocker {
		t.Fatalf("too-old Qt: blocker=%q reason=%q, want %q", blocker, reason, wantBlocker)
	}
	if launch.name != "" {
		t.Fatalf("too-old Qt: launch.name=%q, want no launch (empty)", launch.name)
	}
}
