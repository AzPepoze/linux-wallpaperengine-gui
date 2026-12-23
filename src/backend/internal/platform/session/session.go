// Package session describes the desktop session the app runs in.
package session

import (
	"os"

	"linux-wallpaperengine-gui/src/backend/internal/logger"
)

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
		if err := os.Setenv(typeVariable, detected); err != nil {
			logger.Error("Failed to set %s: %v", typeVariable, err)
		}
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
