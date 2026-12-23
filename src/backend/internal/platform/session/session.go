// Package session describes the desktop session the app runs in.
package session

import "os"

const (
	typeVariable    = "XDG_SESSION_TYPE"
	waylandVariable = "WAYLAND_DISPLAY"
	x11Variable     = "DISPLAY"
	waylandType     = "wayland"
	x11Type         = "x11"
)

// FillType sets XDG_SESSION_TYPE when the desktop did not pass it on: the engine refuses to start without it.
// Every program started later inherits it.
func FillType() {
	if os.Getenv(typeVariable) != "" {
		return
	}
	if detected := detectType(); detected != "" {
		os.Setenv(typeVariable, detected)
	}
}

func detectType() string {
	if os.Getenv(waylandVariable) != "" {
		return waylandType
	}
	if os.Getenv(x11Variable) != "" {
		return x11Type
	}
	return ""
}
