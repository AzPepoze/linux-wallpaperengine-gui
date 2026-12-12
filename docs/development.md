# Development

How to work on the code. Back to the [README](../README.md). First set up the build tools from [Building from source](building.md).

## How it fits together

```
tray app (Go, src/backend)  ──Unix socket──▶  window (Qt 6 + QML, src/frontend)
        │
        └──starts──▶ linux-wallpaperengine (draws the wallpaper)
```

- The **tray app** keeps running. It saves settings, finds wallpapers and starts `linux-wallpaperengine`.
- The **window** only runs while it is open. Closing it frees its memory.
- They talk over a Unix socket. See [Backend API](backend-api.md).

## Folders

| Folder | What is in it |
|---|---|
| `src/backend` | Go tray app |
| `src/frontend` | Qt app: `src` (C++), `qml` (UI), `tests` |
| `src/frontend-old` | Old Svelte/Electron app, kept for reference only |
| `assets` | Icons and translations |
| `packaging` | Distro packages, one folder per distro |
| `xmake` | Build helpers and `xmake` tasks |
| `utils` | Scripts: translations, version, Steam files |
| `docs` | These pages |

## Commands

| Command | What it does |
|---|---|
| `xmake` | Build the app |
| `xmake run` | Run the app |
| `xmake dev` | Debug build, then run the backend (tray, wallpapers) and let it start the debug app |
| `xmake dev-ui` | Same, but the app runs under qmlpreview: save a `.qml` file and the window updates |
| `xmake test` | Run every test (no window opens) |
| `xmake test 'home-*/default'` | Run one area's tests (`home`, `sidebar`, `controls`, ...) |
| `xmake checks` | Build, run every test and every Go check |
| `xmake lint` | Check code style (Go, C++, QML) |
| `xmake fmt` | Fix code style (Go, C++) |
| `xmake qmllint` | Check only the QML files |
| `xmake probe <scenario>` | Run one offscreen UI check in the real app (see [UI probe](#ui-probe)) |

### Tests

Each folder in `src/frontend/tests/` is one area and builds up to three targets:

| Target | Holds |
|---|---|
| `<area>-unit` | All C++ tests of that area, in one program |
| `<area>-ui` | The QML tests of that area |
| `<area>-shot` | A tool that saves screenshots (not a test) |

Tests always run headless. You never need `QT_QPA_PLATFORM=offscreen`.

### UI probe

`app-probe` (`src/frontend/tests/probe/`) runs the real window offscreen against recorded backend data, sends real mouse and wheel input, and prints `PASS` or `FAIL`. Frames and a `timeline.json` are saved under `build/probe/<scenario>/`.

| Scenario | Checks |
|---|---|
| `wheel` | Mouse wheel scrolls the Home grid smoothly by the right distance |
| `resume` | An animated card scrolled away and back resumes without a jump |
| `workshop` | Clicking a Workshop card fills the sidebar |
| `workshoppage` | Changing Workshop page plays the exit, then the enter animation |
| `workshoppage-slow` | Same, with a slow Steam reply: the spinner shows while waiting |
| `workshopfirst` | First Workshop page: spinner, then cards animate in |
| `contextmenu` | Right-click menu animates and stays inside the window |
| `shimmer` | Loading shimmer shows until the preview image arrives |
| `workshopgif` | The Workshop tab icon animates |
| `sidebar-fade` | Picking another card fades the sidebar out, then in, also on rapid clicks |
| `viewswitch` | Grid and list views swap with an animation, and list rows show their preview |
| `hoverflash` | Moving the mouse off a card does not flash its background, in grid and list |

## Translations

Text lives in `assets/i18n/locales/<language>/`. English (`en`) is the source.

1. Add or change text in `en` first.
2. Run `utils/i18n-generate.sh`. It copies new keys into the other languages, marked `[NYT_<LANG>]` ("not yet translated"). The app hides that mark, so users see English until it is translated.
3. Translate the marked lines and remove the mark.
4. Run `utils/i18n-check.sh` to list anything still missing.

The tray menu is drawn by the Go app, so the script also copies its text to `src/backend/internal/i18n/locales/`. Commit those copies too, but never edit them by hand.

## Version

The version is in the `VERSION` file. Change it with `utils/set-version.sh`.

## More

| Page | Topic |
|---|---|
| [Backend API](backend-api.md) | Messages between the tray app and the window |
| [Steam module](steam.md) | Steam Workshop support in the Qt app |
