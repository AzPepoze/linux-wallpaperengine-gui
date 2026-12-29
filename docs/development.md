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

### Tray pause item

The tray menu has **Pause Wallpaper**, which reads **Resume Wallpaper** once every wallpaper is paused. It runs `linux-wallpaperengine --pause` or `--resume` with no other arguments, so it acts on every running wallpaper. The item is shown only when the engine's `--help-json` lists `--pause`; engines without it (azpepoze 0.3.1 or older, and Almamu's engine) hide the item and never run it. The check runs at startup and after each config write.

Known limit: a pause made with the engine command in a terminal is not seen by the tray label.

## Folders

| Folder | What is in it |
|---|---|
| `src/backend` | Go tray app |
| `src/frontend` | Qt app: `src` (C++), `qml` (UI), `tests` |
| `assets` | Icons and translations |
| `packaging` | Distro packages, one folder per distro |
| `install` | The one-command installer (`install/install.sh`): shared steps in `common.sh`, one folder per distro |
| `xmake` | Build helpers and `xmake` tasks |
| `utils` | Scripts: translations, version, Steam files |
| `docs` | These pages |

## Commands

| Command | What it does |
|---|---|
| `xmake` | Build the app. It does not build the test programs or the Gallery |
| `xmake run` | Run the app |
| `xmake dev` | Debug build, then run the backend (tray, wallpapers) and let it start the debug app |
| `xmake dev-ui` | Same, but the app runs under qmlpreview: save a `.qml` file and the window updates |
| `xmake test` | Build and run every test (no window opens) |
| `xmake build lwpe-gui-gallery` | Build the Gallery, a QML app with the controls |
| `xmake test 'home-*/default'` | Run one area's tests (`home`, `sidebar`, `controls`, ...) |
| `xmake checks` | Build, run every test and every Go check |
| `xmake lint` | Check code style (Go, C++, QML) |
| `xmake fmt` | Fix code style (Go, C++) |
| `xmake qmllint` | Check only the QML files |

Builds use Clang and link with lld. Release builds also use ThinLTO (cache in `build/.lto_cache`); debug builds skip LTO.

### Tests

Each folder in `src/frontend/tests/` is one area and builds one `<area>-unit` program with all C++ tests of that area.

Tests cover logic only (models, parsing, backend client, Steam, GIF decoding). UI changes are checked by hand in the running app; there are no QML or screenshot tests.

Tests always run headless. You never need `QT_QPA_PLATFORM=offscreen`.

### Running the app for a check

`.agents/ui-harness/ui-harness.sh` starts the real backend and window on a private Xvfb display, with a fake engine and fake `killall`, `xdg-open` and `notify-send`, and its own HOME. Usage and commands: [UI harness](../.agents/ui-harness/README.md).

## Engine settings

The Settings page builds its engine rows from the engine's option list (`get-engine-options`, see [Backend API](backend-api.md)). A new option that the engine reports shows up with no GUI change. A text option that comes with `choices` (the GPUs found on this machine) is drawn as a dropdown. With `"custom": true` the dropdown also has a Custom entry that shows a text input for any value. Its value is stored in the config key `engineOptions`: one map from the long flag name (`--fps`) to a typed value, where `null` means unset.

`src/frontend/qml/Features/Settings/EngineOptions.js` holds only the translations, the choice labels, the reveal and the control for the options the GUI knows. The order, the headings and the section of each option come from the engine's `settings` list (see [Backend API](backend-api.md)). An option that no settings group lists goes to Advanced under Other. Every other option uses the title and description the engine sends. To change a known option's text, change that table and its keys in `assets/i18n/locales/en/settings.json`.

After adding an engine option:

1. Refresh `.agents/ui-harness/fake-engine-options.json` from the engine's `--help-json`.
2. Replace the GPU and audio device names of this machine with the example names in that file (`Example GPU 1`, `Example Audio Device 1`).
3. Add its text in `en`: `settings.engineOption.<key>` and `settings.engineOption.<key>Desc` in `assets/i18n/locales/en/settings.json`.
4. Run `utils/i18n-generate.sh`.

## Translations

Text lives in `assets/i18n/locales/<language>/`. English (`en`) is the source.

1. Add or change text in `en` first.
2. Run `utils/i18n-generate.sh`. It copies new keys into the other languages, marked `[NYT_<LANG>]` ("not yet translated"). The app hides that mark, so users see English until it is translated.
3. Translate the marked lines and remove the mark.
4. Run `utils/i18n-check.sh` to list anything still missing.

The tray menu is drawn by the Go app, so the script also copies its text to `src/backend/internal/i18n/locales/`. Commit those copies too, but never edit them by hand.

## Version

The version is in the `VERSION` file. Change it with `utils/set-version.sh`.

## Release to the AUR

Pushing a `v*` tag runs the `aur` job, defined in `.github/workflows/release-aur.yml` and called from `.github/workflows/release.yml`. It updates two AUR packages with `packaging/arch/publish.sh`:

| Package | Built from |
|---|---|
| `linux-wallpaperengine-gui-bin` | The release's portable tar, no build (`packaging/arch/aur/linux-wallpaperengine-gui-bin/PKGBUILD`) |
| `linux-wallpaperengine-gui-git` | The repo's newest code (`packaging/arch/aur/linux-wallpaperengine-gui-git/PKGBUILD`) |

The `-git` PKGBUILD and `packaging/arch/PKGBUILD` build through `packaging/arch/steps.sh`, so a build change goes there. The `-bin` PKGBUILD only unpacks the release tar.

The job needs the repo secret `AUR_SSH_PRIVATE_KEY`: a private SSH key whose public key is on the maintainer's AUR account. Without it the job skips with a notice.

To see what would be published, without a key:

```bash
bash packaging/arch/publish.sh linux-wallpaperengine-gui-git 0.7.0 --dry-run
```

Replace `0.7.0` with the version. Add `--skip-checksums` for `linux-wallpaperengine-gui-bin` when its release does not exist yet.

To fix only the AUR package files of a version that is already out, merge the fix into `main`, then:

1. Open **Actions**, pick **Release aur**, then **Run workflow**.
2. Set **version** to the released version, for example `0.7.0`.
3. Set **pkgrel** one higher than the number after the dash on the AUR page: `0.7.0-1` becomes `2`.

## Installer

The README's one command downloads `install/install.sh` from `main`, which then downloads the rest from `main` too:

1. `install/common.sh`, `packaging/shared/lib/launch.sh` and `deps.tsv`.
2. `launch.sh --family` names the distro (arch, debian, fedora, opensuse, or empty).
3. `install/<distro>/install.sh` sets the package file ending and the package manager commands. An unknown distro gets the portable tar.
   - On Arch with `yay` or `paru`, it asks: release package, AUR `-bin` (default) or AUR `-git`. As root, with no terminal or with `LWPE_GUI_INSTALL_YES=1`, it installs the release package.
4. `launch.sh --list-missing` prints the missing packages from `deps.tsv`; the installer asks before it installs them. Add `--bundled-qt` to skip the Qt plugins and QML modules that the tar ships itself.

A downloaded release file is installed only when it matches the sha256 GitHub lists for it.

A new runtime library goes in `deps.tsv` only: the launcher and the installer both read it.

To try a local change without pushing:

| Variable | What it does |
|---|---|
| `LWPE_GUI_INSTALL_BASE_URL` | Where the scripts come from, instead of `main` on GitHub. `file:///path/to/repo` works. |
| `LWPE_GUI_INSTALL_RELEASE_API` | The release JSON to read the download links from, instead of the latest GitHub release. Each asset needs a `digest` (`sha256:<hash>`) before its `browser_download_url`. |
| `LWPE_GUI_INSTALL_YES=1` | Answers yes to every question. |

```bash
LWPE_GUI_INSTALL_BASE_URL=file://$PWD bash install/install.sh
```

## Debugging

| Variable | What it does |
|---|---|
| `LWPE_GUI_TRACE_IMAGES=1` | Logs one line per image download: URL, cache hit, HTTP status, error, size and time. Shown on the **Logs** page under `lwpe_gui.network`. |

## More

| Page | Topic |
|---|---|
| [Backend API](backend-api.md) | Messages between the tray app and the window |
| [Steam module](steam.md) | Steam Workshop support in the Qt app |
