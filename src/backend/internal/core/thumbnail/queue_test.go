package thumbnail

import (
	"encoding/json"
	"io/fs"
	"os"
	"path/filepath"
	"strings"
	"testing"
	"time"
)

// ============================
// Config
// ============================

const (
	queueWaitTimeout = 10 * time.Second
	realRunEnvName   = "THUMB_SRC_DIR"
	realRunThumbSize = 340
)

// ============================
// Tests
// ============================

func TestQueueGeneratesAndReports(t *testing.T) {
	t.Setenv("XDG_CACHE_HOME", t.TempDir())
	srcPath := filepath.Join(t.TempDir(), "preview.gif")
	writeGIF(t, srcPath, solidGIF(t, 300, 2, 10))

	ready := make(chan Ready, 1)
	queue := NewQueue(1, func(r Ready) { ready <- r })
	job, err := NewJob("wp", srcPath, 170)
	if err != nil {
		t.Fatalf("NewJob: %v", err)
	}
	if !queue.Enqueue(job) {
		t.Fatal("Enqueue returned false")
	}

	select {
	case r := <-ready:
		if r.ID != "wp" {
			t.Fatalf("ready = %+v", r)
		}
		stripPath, posterPath, _ := StripPaths(job.DstPath)
		if r.StripPath != ProtocolPath(stripPath) || r.PosterPath != ProtocolPath(posterPath) {
			t.Fatalf("ready strip/poster = %q %q, want %q %q", r.StripPath, r.PosterPath, ProtocolPath(stripPath), ProtocolPath(posterPath))
		}
		if r.StripFrameWidth != 170 || r.StripFrameHeight != 170 || r.StripFrameCount != 2 || r.StripFrameDurationMs != 100 {
			t.Fatalf("ready strip meta = %+v, want 170x170 count 2 duration 100", r)
		}
		// solidGIF loops forever (LoopCount 0): omitted from JSON, and missing/0 means infinite.
		if r.StripLoopCount != 0 {
			t.Fatalf("StripLoopCount = %d, want 0 (infinite)", r.StripLoopCount)
		}
		data, err := json.Marshal(r)
		if err != nil {
			t.Fatal(err)
		}
		if strings.Contains(string(data), "stripLoopCount") {
			t.Fatalf("Ready JSON must omit infinite stripLoopCount: %s", data)
		}
		if !strings.Contains(string(data), `"stripFrameCount":2`) {
			t.Fatalf("Ready JSON missing strip fields: %s", data)
		}
	case <-time.After(queueWaitTimeout):
		t.Fatal("thumbnail-ready not reported")
	}
	stripPath, _, _ := StripPaths(job.DstPath)
	if _, err := os.Stat(stripPath); err != nil {
		t.Fatalf("strip file missing after ready: %v", err)
	}
}

func TestQueueReportsFiniteLoopCount(t *testing.T) {
	t.Setenv("XDG_CACHE_HOME", t.TempDir())
	srcPath := filepath.Join(t.TempDir(), "preview.gif")
	src := solidGIF(t, 64, 2, 10)
	src.LoopCount = -1
	writeGIF(t, srcPath, src)

	ready := make(chan Ready, 1)
	queue := NewQueue(1, func(r Ready) { ready <- r })
	job, err := NewJob("wp", srcPath, 32)
	if err != nil {
		t.Fatalf("NewJob: %v", err)
	}
	if !queue.Enqueue(job) {
		t.Fatal("Enqueue returned false")
	}

	select {
	case r := <-ready:
		if r.StripLoopCount != -1 {
			t.Fatalf("StripLoopCount = %d, want -1 (play once)", r.StripLoopCount)
		}
		data, err := json.Marshal(r)
		if err != nil {
			t.Fatal(err)
		}
		if !strings.Contains(string(data), `"stripLoopCount":-1`) {
			t.Fatalf("Ready JSON must carry finite stripLoopCount: %s", data)
		}
	case <-time.After(queueWaitTimeout):
		t.Fatal("thumbnail-ready not reported")
	}
}

func TestReadyForJobWithoutStripFiles(t *testing.T) {
	job := Job{ID: "wp", DstPath: filepath.Join(t.TempDir(), "wp-1-170-v5")}
	ready := readyForJob(job)
	if ready.ID != "wp" {
		t.Fatalf("ready = %+v", ready)
	}
	if ready.StripPath != "" || ready.PosterPath != "" || ready.StripFrameCount != 0 {
		t.Fatalf("ready strip fields = %+v, want empty without strip files", ready)
	}
}

func TestQueueSkipsInflightJob(t *testing.T) {
	t.Setenv("XDG_CACHE_HOME", t.TempDir())
	srcPath := filepath.Join(t.TempDir(), "preview.gif")
	writeGIF(t, srcPath, solidGIF(t, 64, 1, 10))

	queue := NewQueue(0, func(Ready) {})
	job, err := NewJob("wp", srcPath, 32)
	if err != nil {
		t.Fatalf("NewJob: %v", err)
	}
	queue.inflight[job.DstPath] = struct{}{}

	if queue.Enqueue(job) {
		t.Fatal("Enqueue accepted a job that is already in flight")
	}
}

func TestNewJobUsesCacheDirAndOutputSize(t *testing.T) {
	cacheHome := t.TempDir()
	t.Setenv("XDG_CACHE_HOME", cacheHome)
	srcPath := filepath.Join(t.TempDir(), "preview.gif")
	writeGIF(t, srcPath, solidGIF(t, 300, 1, 10))

	job, err := NewJob("wp", srcPath, 170)
	if err != nil {
		t.Fatalf("NewJob: %v", err)
	}
	if job.OutSize != 170 {
		t.Fatalf("OutSize = %d, want 170", job.OutSize)
	}
	wantDir := filepath.Join(cacheHome, cacheAppDir, thumbsDir)
	if filepath.Dir(job.DstPath) != wantDir {
		t.Fatalf("DstPath dir = %s, want %s", filepath.Dir(job.DstPath), wantDir)
	}
	if !strings.HasSuffix(job.DstPath, "-170-v5") {
		t.Fatalf("DstPath = %s, want suffix -170-v5 (no extension)", job.DstPath)
	}
}

func TestProtocolPathWrapsAbsolutePath(t *testing.T) {
	got := ProtocolPath("/cache/thumbs/wp-1-170-v5-strip.jpg")
	if got != "wallpaper:///cache/thumbs/wp-1-170-v5-strip.jpg" {
		t.Fatalf("ProtocolPath = %s", got)
	}
	data, err := json.Marshal(Ready{ID: "wp", StripPath: got})
	if err != nil {
		t.Fatal(err)
	}
	if !strings.Contains(string(data), `"stripPath":"wallpaper:///cache/thumbs/wp-1-170-v5-strip.jpg"`) {
		t.Fatalf("Ready JSON = %s", data)
	}
}

// TestRealDirectory times thumbnail generation for every GIF under THUMB_SRC_DIR.
// Run: THUMB_SRC_DIR=/path/to/workshop go test ./internal/core/thumbnail -run TestRealDirectory -v
func TestRealDirectory(t *testing.T) {
	root := os.Getenv(realRunEnvName)
	if root == "" {
		t.Skipf("%s not set", realRunEnvName)
	}
	t.Setenv("XDG_CACHE_HOME", t.TempDir())

	count := 0
	err := filepath.WalkDir(root, func(path string, entry fs.DirEntry, err error) error {
		if err != nil || entry.IsDir() || !strings.EqualFold(filepath.Ext(path), ".gif") {
			return err
		}
		job, err := NewJob(filepath.Base(filepath.Dir(path)), path, realRunThumbSize)
		if err != nil {
			t.Logf("skip %s: %v", path, err)
			return nil
		}
		start := time.Now()
		genErr := Generate(job)
		elapsed := time.Since(start)
		count++
		if genErr != nil {
			t.Logf("FAIL %s: %v", path, genErr)
			return nil
		}
		t.Logf("%8s %4dpx %s", elapsed.Round(time.Millisecond), job.OutSize, path)
		return nil
	})
	if err != nil {
		t.Fatalf("walk: %v", err)
	}
	t.Logf("generated %d thumbnails", count)
}
