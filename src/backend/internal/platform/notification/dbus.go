package notification

import (
	"github.com/godbus/dbus/v5"
)

// ============================
// Config
// ============================

const (
	dbusService     = "org.freedesktop.Notifications"
	dbusPath        = "/org/freedesktop/Notifications"
	dbusMethod      = "org.freedesktop.Notifications.Notify"
	dbusAppName     = "Linux Wallpaper Engine"
	urgencyCritical = byte(2)
	neverExpires    = int32(0)
)

// ============================
// Main logic
// ============================

// SendDBus shows one desktop notification through org.freedesktop.Notifications.
func SendDBus(title, body string) error {
	bus, err := dbus.SessionBus()
	if err != nil {
		return err
	}
	hints := map[string]dbus.Variant{"urgency": dbus.MakeVariant(urgencyCritical)}
	call := bus.Object(dbusService, dbusPath).Call(
		dbusMethod, 0, dbusAppName, uint32(0), "", title, body, []string{}, hints, neverExpires,
	)
	return call.Err
}
