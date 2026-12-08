package launcher

import "testing"

func TestChooseBackend(t *testing.T) {
	tests := []struct {
		name              string
		requested         string
		qtBlocker         string
		electronAvailable bool
		wantChoice        string
		wantReason        string
	}{
		{"electron requested", "electron", "", true, "electron", ""},
		{"unknown value uses electron", "gtk", "", true, "electron", ""},
		{"qt ready", "qt", "", true, "qt", ""},
		{"qt blocked, electron exists", "qt", "Qt 6.4.2 found, 6.5 or newer needed", true, "electron", "Qt 6.4.2 found, 6.5 or newer needed"},
		{"qt blocked, no electron", "qt", "Qt UI binary not found at /x", false, "", "Qt UI binary not found at /x"},
	}
	for _, test := range tests {
		t.Run(test.name, func(t *testing.T) {
			choice, reason := chooseBackend(test.requested, test.qtBlocker, test.electronAvailable)
			if choice != test.wantChoice || reason != test.wantReason {
				t.Fatalf("chooseBackend() = (%q, %q), want (%q, %q)", choice, reason, test.wantChoice, test.wantReason)
			}
		})
	}
}
