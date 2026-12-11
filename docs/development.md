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
| `xmake probe <scenario>` | Run one offscreen UI probe scenario (`wheel`, `resume`, `workshop`, `workshopgif`, `workshoppage`, `workshoppage-slow`, `workshopfirst`, `contextmenu`, `shimmer`, `sidebar-fade`) |

### Tests

Each folder in `src/frontend/tests/` is one area and builds up to three targets:

| Target | Holds |
|---|---|
| `<area>-unit` | All C++ tests of that area, in one program |
| `<area>-ui` | The QML tests of that area |
| `<area>-shot` | A tool that saves screenshots (not a test) |

Tests always run headless. You never need `QT_QPA_PLATFORM=offscreen`.

### UI probe

`app-probe` (`src/frontend/tests/probe/`) drives the real `Main.qml` with the real `AppServices` offscreen against a replayed backend (generated fixtures in `tests/probe/fixtures/`, no real paths). It sends real input events to the window — wheel events with the captured Wayland mouse shape (`angleDelta.y = ±120`, `pixelDelta.y = ±15`, touchpad device type) and real mouse clicks — never calls QML functions directly, and records frames plus `timeline.json` under `build/probe/<scenario>/`. Each run prints `PASS`/`FAIL` with numbers and the wall time.

| Command | What it checks |
|---|---|
| `xmake probe wheel [scrollSpeed] [notches]` | Home grid scroll distance equals `notches × 120 × scrollSpeed` clamped to the content end (±5%), spread over ≥6 frames with no frame over 40% of the total, and monotonic. `contentY` is sampled on every `frameSwapped` for 2 s. |
| `xmake probe resume` | An animated-strip preview card scrolled out of view and back resumes on the same frame with no pixel shift against the pre-cull grab. |
| `xmake probe workshop` | Clicking the first workshop card (fake Steam service, 3 items) shows title, author, description and tags in the sidebar; the Apply enabled state is dumped. |
| `xmake probe workshoppage` | Workshop Next page change plays the card exit animation first (old cards fade over ≥3 sampled frames), new page cards appear only after old opacity reaches 0 and ramp in staggered over ≥3 sampled frames, and the grid is never empty without the spinner. Every card is also sampled on every rendered frame from its first frame: its first sampled opacity must be ≤0.05 and its opacity must never decrease while entering (no full-opacity flash before the enter starts). |
| `xmake probe workshoppage-slow` | Same page change with a 1500 ms delayed fake Steam reply, in grid mode and then list mode: exit plays, the spinner is visible while waiting, then the new cards enter staggered. |
| `xmake probe workshopfirst` | Opening the Workshop tab with a 1500 ms delayed first page: the loading spinner shows while waiting, then the first cards enter animated with the same per-frame first-frame checks. |
| `xmake probe contextmenu` | Right-clicking a card animates the context menu (opacity or scale changes across ≥3 frames) and leaves it fully visible inside the window. |
| `xmake probe shimmer` | Workshop cards served by a delayed local image server (2 s) show an animating shimmer (band moves) before the reply and hide it after the preview is ready. |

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
