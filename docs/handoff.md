# Handoff

State of the `qml` branch when work was paused. Delete this file once the open items are done.

## State

- Branch `qml` is ahead of `origin/qml` and not pushed. Build and the full suite pass: `xmake build`, `xmake test` (19/19), `cd src/backend && go test ./...`.
- All probe scenarios pass on `qml`: `wheel`, `resume`, `workshop`, `workshopgif`, `workshoppage`, `workshoppage-slow`, `workshopfirst`, `contextmenu`, `shimmer`, `sidebar-fade`, `viewswitch`, `hoverflash`.
- Check a UI change in the real app with `xmake probe <scenario>` (see [development.md](development.md)). A fix counts as done only when its probe passes, not only its unit test.

## Paused work

| Item | Where | State |
|---|---|---|
| Stat chips (views/likes) in list rows: icon and number centred vertically, coloured like the Electron app, one shared chip | worktree `.worktrees/oc-stat` | Stopped before any change. Start again from the request. |
| Workshop sidebar keeps the old wallpaper while it fades out (Home already does this via `displayedContentKey` in `Layout/SidebarShell.qml`) | worktree `.worktrees/oc-wssb` | Stopped with 2 uncommitted files. Review or discard, then finish and add a `workshop-sidebar-fade` probe. |

## Open items

- Infinite scroll in Workshop: appended cards pop in without the enter animation.
- `get-playlists` still retries every 30 s after "Wallpaper Engine configuration not found". Wanted: fetch once, then only on reconnect, config change or user refresh.
- UI lag under high CPU load: most animations run on the GUI thread. Proposed: move card, page, menu and shimmer animations to Animator types (render thread), add a probe that runs with the CPU kept busy. Not started; waiting for a decision.
- The real startup "Problems found" system dialog (zenity, else kdialog) has only been tested with a fake runner, never opened for real.
- Copy File Path (clipboard helper); two QML types are both named `Strings`.
- Replace the Go backend with C++ in stages (decided: keep two processes, previews and scan first).
- Test the AppImage/zip in a clean container.

## Gotchas

- Go tests used to overwrite the real user config. Fixed: `internal/testutil.RunMain` gives every package a temp HOME and fails if the real config changes. Keep new packages that touch `config` on that `TestMain`.
- The QTest crash handler can deadlock, so a crash looks like a hang. Run test binaries with `QTEST_DISABLE_STACK_DUMP=1`.
- A Wayland mouse can report itself as a touchpad. Wheel handling tells them apart by scroll phase (`Controls/SmoothWheelScroll.qml`).
- Popup `opened` turns true only after the enter transition ends; probes that sample animations must count from `visible`.
- Grid delegates are recycled: animation and preview state must come from the item key, not the delegate.
- Never open windows on the user's screen from tests or probes: offscreen only.
