package main

import (
	"linux-wallpaperengine-gui/src/backend/internal/app"
	"linux-wallpaperengine-gui/src/backend/internal/platform/session"
)

func main() {
	session.FillType()
	options := app.ParseOptions()
	application := app.NewApp(options)
	application.Run()
}
