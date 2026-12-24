# Working on this repo

For coding agents. People start with [CONTRIBUTING.md](CONTRIBUTING.md).

## Read first

- [docs/development.md](docs/development.md): how the parts fit, folders, commands, tests, translations, version.
- [docs/building.md](docs/building.md): build tools and packages per distro.
- [docs/backend-api.md](docs/backend-api.md): messages between the Go tray app and the Qt window.

## Branches

- Pull requests go into `dev`, never `main`.
- The Qt/QML port is on `qml`. The old Electron app was removed; it is in git history under `src/frontend-old` (up to commit 26df27c). "Same as Electron" means matching what that code did (texts, timings, easing).

## Building

- In a git worktree, plain `xmake` builds the main tree, not the worktree. Run every xmake command with `-P .` from the worktree root. Check with `xmake show -P .`: `projectdir` must be the worktree.
- One build at a time: a cold build uses every core and several GiB of RAM, and two at once make the desktop lag. Parallel agents share one lock, so each build gets every core in turn, at the lowest priority so the desktop stays smooth:

  ```
  nice -n 19 ionice -c3 flock <scratch-dir>/xmake.lock xmake build -P .
  ```

- Trust the `xmake build` output over editor (clangd) errors. clangd often can't find the Qt headers and reports false errors.

## Checking a change

- Tests cover logic only. UI changes are checked by hand by the user in the running app. Agents build and run `xmake test`, and launch the app only through `utils/ui-harness/ui-harness.sh` (isolated from the real session). No QML or screenshot test files.
- `xmake checks` must pass before a pull request.

## Code conventions

- User-visible text: a translation key in `assets/i18n/locales/<language>/`, read through the helper the file already uses (`Strings.t(...)` or a local `tr(...)`; the C++ side is `I18n::t`). Never hard-code text. Add new text in `en` only, then run `utils/i18n-generate.sh` so other languages get the `[NYT_<LANG>]` mark. Never write translations yourself.
- Animations: wrap every duration in `Theme.duration(ms)` (0 in performance mode). Reuse `Controls/EasedAnimation.qml` and the curves in `Theme/Theme.qml`.
- Logging: Qt logging categories in `src/frontend/src/core/log_categories.*` (`lwpe_gui.*`).
