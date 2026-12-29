# Backend API

The Go backend talks to the Qt UI over a Unix socket.
The socket path is `<temp dir>/linux-wallpaperengine-gui.sock`.

## Wire format

Each message is one JSON object. Requests and responses share the same connection.

| Message | Shape |
|---|---|
| Request | `{"id": 1, "method": "name", "params": {...}}` |
| Response | `{"id": 1, "result": ...}` or `{"id": 1, "error": "text"}` |
| Event | `{"method": "name", "params": ...}` (no `id`) |

- Every request gets one response with the same `id`.
- Unknown methods return `error: "unknown method: <name>"`.
- Write methods reply `{"success": true}` on success, or an `error` string.

## Methods

### System

| Method | Params | Result |
|---|---|---|
| `ping` | none | `"pong"` |
| `quit` | none | `"ok"`, then the backend exits |
| `open-ui` | none | `{"status": "starting"}` when no window runs and the UI was started; `{"status": "reopening"}` when the window is closing and the UI starts again on its own once the old one exits; `{"status": "already_running"}` when the window is open (the `show-window` event is sent) |
| `ui-closing` | none | `{"success": true}`. The window tells the backend it is closing to the tray, so the next `open-ui` reopens it. |
| `restart-ui` | none | `"ok"`, then the UI is restarted |
| `set-language` | language code (string) | `{"success": true}` |

### Config

| Method | Params | Result |
|---|---|---|
| `get-config` | none | full config object |
| `write-config` | full config object | `{"success": true}` (replaces the whole config) |
| `update-config` | partial config object, deep-merged into the stored config | `{"success": true}` (does not re-apply wallpapers) |
| `open-config-editor` | none | `{"success": true}` |
| `toggle-autostart` | `true` or `false` | `{"success": true}` |

### Displays

| Method | Params | Result |
|---|---|---|
| `get-screens` | none | `{"success": true, "screens": [...]}` |

### Wallpapers

| Method | Params | Result |
|---|---|---|
| `apply-wallpapers` | none | `{"success": true}` |
| `load-wallpapers` | none | `{"success": true, "wallpapers": {}, "streamId": number, "selectedWallpaper", "workshopPathValid", "wallpaperEnginePathValid"}`. The list follows as `wallpapers-batch` events with the same `streamId`. |
| `get-wallpaper-details` | `{"id": string}` | `{"projectData": {...}}`: the full `project.json` object. Error `wallpaper not found` for an unknown id. |
| `get-wallpaper-project-data` | `{"id": string}` | `{"success": true, "properties": ...}` |
| `get-wallpaper-base-path` | none | workshop path (string); `""` when the folder is not found |
| `get-builtin-wallpaper-base-path` | none | built-in wallpaper path (string) |
| `get-assets-base-path` | none | Wallpaper Engine path (string); `""` when the folder is not found or has no `assets` folder |
| `get-engine-info` | none | `{"implementation": "azpepoze" \| "almamu" \| "", "path": string}`: the linux-wallpaperengine build in use and its resolved executable path. Both fields are `""` when no executable is found. |
| `get-engine-options` | none | `{"success": true, "groups": [...], "settings": [...]}`: the option groups of the linux-wallpaperengine build in use, and `settings`, the settings page sections in display order (`{section, heading, options}`, `options` as long names; `section` is `general`, `audio`, `interaction` or `advanced`, and `heading` is `""` for none). An azpepoze build reports its list through `--help-json`; any other build, or an unusable answer, gives the built-in list (`src/backend/internal/platform/engine/builtin-options.json`). Each option also has `custom` (bool, missing means false): with `choices` and `custom: true`, any typed value is accepted besides the choices. |
| `kill-all-wallpapers` | none | `{"success": true}` |
| `kill-wallpaper` | `{"folderName": string}` | `{"success": true}` |
| `start-preview` | `{"wallpaperId": string, "geometry": string}` | `{"success": true}` |
| `stop-preview` | none | `{"success": true}` |
| `is-preview-running` | none | `{"running": bool}` |

### Wallpaper settings

These change the config, then (except `update-config`) re-apply wallpapers.

| Method | Params | Notes |
|---|---|---|
| `set-wallpaper` | `{"id": string or null, "screen"?: string}` | No `screen` (or empty) sets every connected screen. In clone or span mode, also sets `globalWallpaper`. |
| `toggle-clone-mode` | `{"enabled": bool, "globalWallpaper"?: string or null}` | On: turns span mode off. `globalWallpaper` is set only when the key is present. |
| `toggle-span-mode` | `{"enabled": bool, "globalWallpaper"?: string or null}` | On: turns clone mode off. Same `globalWallpaper` rule. |
| `clear-all-wallpapers` | none | Removes every screen assignment. |
| `save-wallpaper-property` | `{"id": string, "key": string, "value": string}` | Stores one property value. |
| `reset-wallpaper-property` | `{"id": string, "key": string}` | Removes one property value. |
| `reset-wallpaper-properties` | `{"id": string}` | Removes all property values of a wallpaper. |

### Filters

| Method | Params | Result |
|---|---|---|
| `get-installed-filters` | none | `{"success": true, "filters": ...}` |
| `save-installed-filters` | filter object | `{"success": true}` |
| `get-workshop-filters` | none | `{"success": true, "filters": ...}` |
| `save-workshop-filters` | filter object | `{"success": true}` |

### Playlists

| Method | Params | Result |
|---|---|---|
| `get-playlists` | none | `{"success": true, "playlists": ...}` |
| `create-playlist` | `{"name": string}` | `{"success": true}` |
| `rename-playlist` | `{"oldName": string, "newName": string}` | `{"success": true}`. A running cycle and the app config (`playlist` and every screen's playlist) switch to the new name. |
| `delete-playlist` | `{"name": string}` | `{"success": true}` |
| `update-playlist-wallpapers` | `{"name": string, "items": [string]}` | `{"success": true}`. A running cycle of that playlist uses the new items from its next change; nothing is applied now. |
| `start-playlist` | `{"playlistName": string, "intervalMinutes": number, "screenName"?: string}` | `{"success": true}` |
| `stop-playlist` | `{"screenName"?: string}` | `{"success": true}`. Clears the playlist and interval of that screen in the app config (`Global` clears every screen). |
| `update-playlist-interval` | `{"playlistName": string, "intervalMinutes": number, "screenName"?: string}` | `{"success": true}` |
| `get-playlist-status` | none | `{"success": true, "status": ...}` |

The app's `playlistInterval` setting and the running cycle change only when `playlistName` is the playing playlist (`playlist` setting). The playlist's own saved interval always changes.

## Events

Events have no `id`. Any connected client receives them.

| Event | Params | When |
|---|---|---|
| `log` | `{"type": string, "category": string, "level": string, "message": string}` | Every backend log line. `category` is the badge label (Backend, Frontend, Wallpaper, UI); `level` is `info` or `error`. |
| `wallpapers-batch` | `{"streamId": number, "wallpapers": {...}, "done": bool, "error": string (optional)}` | Sent to the connection that called `load-wallpapers`, never broadcast. Up to 50 wallpapers per event; the last one has `done: true` and may carry none. `projectData` holds only the list keys (`title`, `description`, `file`, `type`, `tags`, `version`, `workshopid`, `contentrating`, `approved`). Use `get-wallpaper-details` for the rest. |
| `screens-changed` | none | The display layout changed. Wallpapers were re-applied. |
| `show-window` | none | A window open was asked while the window is already running. Show, raise and activate it. |

## Related

- Startup checks: `src/backend/internal/platform/requirements` (what is checked and the message format).
- UI launch (Qt only): `src/backend/internal/ui/launcher`.
- [Development](development.md) - how the parts fit and how to build and test.
