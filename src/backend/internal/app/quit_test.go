package app

import (
	"path/filepath"
	"testing"
	"time"
)

func TestQuitWithoutRunningInstance(t *testing.T) {
	cases := []struct {
		name    string
		stopped bool
		want    string
	}{
		{"nothing to stop", false, "No running instance."},
		{"wallpapers left", true, "No running instance. Stopped wallpaper processes."},
	}
	for _, test := range cases {
		t.Run(test.name, func(t *testing.T) {
			missingSocket := filepath.Join(t.TempDir(), "missing.sock")
			stop := func() (bool, error) { return test.stopped, nil }

			message, err := quitRunning(missingSocket, time.Second, stop)
			if err != nil {
				t.Fatalf("quitRunning failed: %v", err)
			}
			if message != test.want {
				t.Fatalf("got %q, want %q", message, test.want)
			}
		})
	}
}
