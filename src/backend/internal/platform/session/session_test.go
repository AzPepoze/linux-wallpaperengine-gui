package session

import (
	"os"
	"testing"
)

func TestFillType(t *testing.T) {
	cases := []struct {
		name, sessionType, wayland, x11, want string
	}{
		{"missing on wayland", "", "wayland-1", ":0", "wayland"},
		{"missing on x11", "", "", ":0", "x11"},
		{"already set", "x11", "wayland-1", ":0", "x11"},
		{"no display at all", "", "", "", ""},
	}
	for _, test := range cases {
		t.Run(test.name, func(t *testing.T) {
			t.Setenv(typeVariable, test.sessionType)
			t.Setenv(waylandVariable, test.wayland)
			t.Setenv(x11Variable, test.x11)

			FillType()

			if got := os.Getenv(typeVariable); got != test.want {
				t.Errorf("%s = %q, want %q", typeVariable, got, test.want)
			}
		})
	}
}
