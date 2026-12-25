package engine

import (
	"os"
	"path/filepath"
	"testing"
	"time"
)

func writeEngineAt(t *testing.T, path string, body string) {
	t.Helper()

	if err := os.WriteFile(path, []byte("#!/bin/sh\n"+body+"\n"), 0755); err != nil {
		t.Fatalf("failed to write fake engine: %v", err)
	}
}

func writeFakeEngine(t *testing.T, body string) string {
	t.Helper()

	path := filepath.Join(t.TempDir(), "fake-linux-wallpaperengine")
	writeEngineAt(t, path, body)
	return path
}

// versionEngineBody answers `--version` with versionLine and refuses any other argument.
func versionEngineBody(versionLine string) string {
	return "case \"$1\" in\n--version) echo '" + versionLine + "' ;;\n*) exit 1 ;;\nesac"
}

func TestResolveExecutable(t *testing.T) {
	if got := ResolveExecutable(""); got != "linux-wallpaperengine" {
		t.Fatalf("expected default executable, got %q", got)
	}
	if got := ResolveExecutable("   "); got != "linux-wallpaperengine" {
		t.Fatalf("expected default executable for blank input, got %q", got)
	}
	if got := ResolveExecutable("/opt/engine/linux-wallpaperengine"); got != "/opt/engine/linux-wallpaperengine" {
		t.Fatalf("expected custom executable to be preserved, got %q", got)
	}
}

func TestDetectReadsVersionLine(t *testing.T) {
	tests := []struct {
		name string
		body string
		want bool
	}{
		{name: "released build", body: versionEngineBody("linux-wallpaperengine 0.2.0"), want: true},
		{name: "azpepoze build", body: versionEngineBody("linux-wallpaperengine 0.2.0 (azpepoze)"), want: true},
		{
			name: "version line among other lines",
			body: "case \"$1\" in\n--version) echo 'starting up'; echo 'linux-wallpaperengine 0.2.0 (azpepoze)'; echo 'trailing noise' ;;\n*) exit 1 ;;\nesac",
			want: true,
		},
		{name: "other text", body: versionEngineBody("linux-wallpaperengine harness-fake 0.0.0"), want: false},
		{
			name: "non-zero exit",
			body: "case \"$1\" in\n--version) echo 'linux-wallpaperengine 0.2.0 (azpepoze)'; exit 1 ;;\n*) exit 1 ;;\nesac",
			want: false,
		},
	}
	for _, test := range tests {
		t.Run(test.name, func(t *testing.T) {
			script := writeFakeEngine(t, test.body)
			if got := Detect(script); got != test.want {
				t.Fatalf("Detect() = %v, want %v", got, test.want)
			}
		})
	}
}

func TestDetectHangTimesOutAndFallsBack(t *testing.T) {
	previousTimeout := probeTimeout
	probeTimeout = 250 * time.Millisecond
	t.Cleanup(func() { probeTimeout = previousTimeout })

	script := writeFakeEngine(t, `exec sleep 10`)

	start := time.Now()
	if Detect(script) {
		t.Fatalf("expected upstream fallback on timeout")
	}
	if elapsed := time.Since(start); elapsed > 3*time.Second {
		t.Fatalf("detection took too long to time out: %v", elapsed)
	}
}

func TestDetectMissingThenInstalledAtSamePath(t *testing.T) {
	path := filepath.Join(t.TempDir(), "linux-wallpaperengine")

	if Detect(path) {
		t.Fatalf("expected missing engine to be upstream")
	}

	writeEngineAt(t, path, versionEngineBody("linux-wallpaperengine 0.2.0 (azpepoze)"))
	if !Detect(path) {
		t.Fatalf("expected engine installed at the same path to be detected")
	}
}

func TestDetectReplacedFileIsProbedAgain(t *testing.T) {
	path := writeFakeEngine(t, versionEngineBody("linux-wallpaperengine harness-fake 0.0.0"))
	if Detect(path) {
		t.Fatalf("expected non-azpepoze engine to be upstream")
	}

	writeEngineAt(t, path, versionEngineBody("linux-wallpaperengine 0.2.0 (azpepoze)"))
	if !Detect(path) {
		t.Fatalf("expected replaced azpepoze engine to be detected")
	}
}

func TestDetectTimeoutIsNotCached(t *testing.T) {
	previousTimeout := probeTimeout
	probeTimeout = 250 * time.Millisecond
	t.Cleanup(func() { probeTimeout = previousTimeout })

	marker := filepath.Join(t.TempDir(), "ready")
	script := writeFakeEngine(t, "case \"$1\" in\n--version)\nif [ -f '"+marker+"' ]; then echo 'linux-wallpaperengine 0.2.0 (azpepoze)'; exit 0; fi\nexec sleep 10 ;;\n*) exit 1 ;;\nesac")

	if Detect(script) {
		t.Fatalf("expected upstream fallback on timeout")
	}

	if err := os.WriteFile(marker, nil, 0644); err != nil {
		t.Fatalf("failed to create marker: %v", err)
	}
	if !Detect(script) {
		t.Fatalf("expected engine to be detected after the timeout was not cached")
	}
}

func TestIdentifyReportsBuildAndPath(t *testing.T) {
	azpepoze := writeFakeEngine(t, versionEngineBody("linux-wallpaperengine 0.2.0 (azpepoze)"))
	almamu := writeFakeEngine(t, `exit 1`)
	missing := filepath.Join(t.TempDir(), "missing-engine")

	tests := []struct {
		name       string
		customPath string
		wantImpl   string
		wantPath   string
	}{
		{name: "azpepoze build", customPath: azpepoze, wantImpl: "azpepoze", wantPath: azpepoze},
		{name: "almamu build", customPath: almamu, wantImpl: "almamu", wantPath: almamu},
		{name: "not found", customPath: missing, wantImpl: "", wantPath: ""},
	}
	for _, test := range tests {
		t.Run(test.name, func(t *testing.T) {
			got := Identify(test.customPath)
			if got.Implementation != test.wantImpl || got.Path != test.wantPath {
				t.Fatalf("Identify(%q) = %+v, want implementation %q path %q", test.customPath, got, test.wantImpl, test.wantPath)
			}
		})
	}
}
