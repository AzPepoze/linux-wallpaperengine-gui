# UI harness

Starts the real Go backend and the Qt window on a private Xvfb display, drives them and captures them. Nothing reaches the real session.

## Isolation

- Own Xvfb display (first free number from `:99`), own private D-Bus session that cannot start services, so links go to the logging `xdg-open` and never to the real desktop, no window manager (none is installed).
- `HOME`, `XDG_*` and `TMPDIR` point into the state dir. With `--steam`, the real `~/.steam` and `~/.local/share/Steam` are symlinked in so the Steam API can connect. Without it the app sees Steam as off.
- `PATH` starts with the state dir's `bin/`: a logging `killall`, `xdg-open`, `notify-send`, and a fake `linux-wallpaperengine`. The fake answers `--version` with `linux-wallpaperengine 0.0.0 (azpepoze)` and `--help-json` with `fake-engine-options.json` (the copy in this folder), accepts `--pause`/`--resume` with exit 0, and logs every call. With `start --engine almamu` it is Almamu's engine: no version line, never `--help-json`, it only sleeps. Every call goes to `engine.log`.
- Wallpaper Engine dir is a copy of `config.json` with links to `assets`. The workshop dir is read only.
- Only processes the harness started are stopped (checked by their environment).

## Commands

Set `LWPE_GUI_HARNESS_DIR` to the state dir that `start` prints. If Wallpaper Engine is not in the default Steam library, set `LWPE_GUI_HARNESS_STEAM_LIBRARY` to the library folder that has it (the one with `steamapps` inside).

| Command | What it does |
|---|---|
| `start [--build-dir DIR] [--backend B] [--app A] [--size WxH] [--config key=json ...] [--no-window] [--steam] [--engine azpepoze|almamu]` | Starts Xvfb, the backend and the window. Waits until the window is mapped and two shots 0.2 s apart are not blank. `--no-window` starts the backend minimized and waits for a `ping` reply instead. `--engine` picks the fake engine's mode (default `azpepoze`). |
| `click X Y [button]`, `move X Y`, `scroll X Y N` | Mouse, in screen coordinates. `N` > 0 scrolls up. |
| `drag X1 Y1 X2 Y2 [STEPS]` | Press left at X1 Y1, move in STEPS (default 20) steps to X2 Y2, release. |
| `type TEXT`, `key KEY` | Keyboard, sent to the app window. |
| `shot OUT.png [WxH+X+Y] [--zoom N]` | Screenshot of the screen or a part of it. |
| `record OUTDIR SECONDS [WxH+X+Y] [--fps N] -- <command...>` | Records the screen, runs the command after 0.3 s, writes `frame-NNNN.png` and `contact-sheet.png` (max 40 frames, evenly picked). |
| `rpc METHOD [JSON params]` | One request to the isolated socket; prints the reply. |
| `run-backend [ARGS...]` | Runs the isolated backend once with ARGS (for example `--quit`) in the same environment as `start`, with the logging `killall` first in PATH; prints its `TMPDIR` and `killall` path first, returns its exit code. Works with or without a running harness. |
| `logs`, `engine-log`, `config` | Backend log, fake engine calls, isolated `config.json`. |
| `windows` | `WM_CLASS`, `_GTK_APPLICATION_ID` and first `_NET_WM_ICON` size of the app window. |
| `close-window` | Asks the app window to close (`WM_DELETE_WINDOW`). |
| `stop` | Stops what `start` started. |

## Example

```bash
export LWPE_GUI_HARNESS_DIR="$(mktemp -d)"
.agents/ui-harness/ui-harness.sh start
.agents/ui-harness/ui-harness.sh shot "$LWPE_GUI_HARNESS_DIR/home.png"
.agents/ui-harness/ui-harness.sh stop
```

## Limits

- Playlists are saved in Wallpaper Engine's own `config.json`. The state dir holds a fake Steam library (`library/steamapps`) with a copy of that file, so playlist actions never touch the real one.
