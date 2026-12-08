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
		if r.ID != "wp" || r.ThumbPath != ProtocolPath(job.DstPath) {
			t.Fatalf("ready = %+v", r)
		}
	case <-time.After(queueWaitTimeout):
		t.Fatal("thumbnail-ready not reported")
	}
	if !Exists(job) {
		t.Fatal("thumbnail file missing after ready")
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
	if !strings.HasSuffix(job.DstPath, "-170-v4.gif") {
		t.Fatalf("DstPath = %s, want suffix -170-v4.gif", job.DstPath)
	}
}

func TestProtocolPathWrapsAbsolutePath(t *testing.T) {
	got := ProtocolPath("/cache/thumbs/wp-1-170.gif")
	if got != "wallpaper:///cache/thumbs/wp-1-170.gif" {
		t.Fatalf("ProtocolPath = %s", got)
	}
	data, err := json.Marshal(Ready{ID: "wp", ThumbPath: got})
	if err != nil {
		t.Fatal(err)
	}
	if !strings.Contains(string(data), `"thumbPath":"wallpaper:///cache/thumbs/wp-1-170.gif"`) {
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
