# Steam module (Qt)

The C++ Steam module replaces `src/frontend/main/services/workshopService.ts` (steamworks.js) in the Qt app.

## Status

| Part | State |
|---|---|
| `SteamService` interface (async, signals) | Done |
| Query fallback and 50-per-page merge | Done, tested |
| Unsubscribe emits `killWallpaperRequested` first | Done, tested |
| Callback pump runs only while busy | Done, tested |
| Missing library → `available = false` with reason | Done, tested |
| `FakeSteamService` with canned JSON resource | Done |
| `SteamworksAdapter` (real Steamworks calls) | Done, builds; live check needs a running Steam client |

## Steamworks headers (build time)

The headers are not in git. `utils/fetch-steamworks-headers.sh` downloads the `steamworks-sys` crate, checks its sha256, and extracts `steam/*.h` to `build/third_party/steamworks/steam/` (gitignored).

- Pinned crate: `steamworks-sys` 0.12.2 (SDK headers with `STEAMUGC_INTERFACE_VERSION021`).
- Why this version: the shipped `libsteam_api.so` (from steamworks.js 0.4.0) exports `SteamAPI_SteamUGC_v020`. No crate has exactly v020. 0.12.x has every `SteamAPI_ISteamUGC_*` flat function the `.so` exports, plus 2 newer ones. 0.11.0 lacks 4 of them.
- Only the tail of `SteamUGCDetails_t` changed in v021 (`m_ulTotalFilesSize`). The fields read by the adapter come before it.
- The adapter calls the `.so`'s own `SteamAPI_SteamUGC_v020` accessor. Headers give types and IDs only; nothing is linked.
- CMake runs the script with `execute_process` before configuring (`src/qt/src/steam/CMakeLists.txt`).

### xmake (other branch)

Call the same script before build: `before_build` (or `on_load`) runs `bash utils/fetch-steamworks-headers.sh`, then add `build/third_party/steamworks` as a private include dir for the `wpe_steam` target. The script is idempotent.

## Runtime library

`SteamApi` (`SteamApi.h/.cpp`) loads `libsteam_api.so` with `QLibrary` and resolves each symbol by name. Lookup order:

1. Next to the app binary.
2. `LWEG_STEAM_API_PATH` (a file, or a directory that contains `libsteam_api.so`).
3. `node_modules/steamworks.js/dist/linux64/libsteam_api.so` in the current directory or any parent (dev), then the same walk from the app binary directory.

The search is in `findSteamLibrary` (`SteamLibraryLookup.h/.cpp`), a pure function that `SteamApi` calls.

If none is found, or a symbol is missing, the service reports `available = false` with the reason.

## Init and calls

- Like steamworks-rs: `SteamAppId` and `SteamGameId` are set to `431960`, then `SteamAPI_InitFlat`, then `SteamAPI_ManualDispatch_Init`.
- Calls are flat API with manual dispatch. `pumpCallbacks` runs `ManualDispatch_RunFrame`, reads each `SteamAPICallCompleted_t`, and gets the result with `ManualDispatch_GetAPICallResult`.
- Operations match `workshopService.ts`: `getItems` (details query), `getItem` (details query with long description), `getAllItems` (page query with tags, match-any, search text, metadata and additional previews), `subscribe`, `unsubscribe`, `subscribedItems`, `itemState`, `downloadInfo`, `installInfo`.

## Design

- `SteamService` (abstract `QObject`): each async call returns a request id. The result arrives on `requestFinished(requestId, result, error)`. Calls that can answer at once emit before returning.
- `AdapterSteamService`: all logic. It talks to a `SteamAdapter` (plain C++ types, callbacks as `std::function`).
- `SteamworksService` = `AdapterSteamService` + `SteamworksAdapter` (flat Steamworks API).
- `FakeSteamService` = `AdapterSteamService` + `FakeAdapter` with canned data from `resources/canned_items.json`.
- The callback pump (`QTimer`, 100 ms) runs only while a request is pending or a download is watched. Download progress is polled every 10 ticks and emitted as `downloadProgress`.

## Files

| File | Purpose |
|---|---|
| `utils/fetch-steamworks-headers.sh` | Fetches and verifies the Steamworks headers at build time |
| `src/qt/src/steam/CMakeLists.txt` | Runs the fetch, builds static lib `wpe_steam`, adds tests |
| `src/qt/src/steam/SteamConstants.h` | App id, page sizes, query and item fallbacks, state bits |
| `src/qt/src/steam/SteamTypes.h` | Plain item, query, page and result types |
| `src/qt/src/steam/SteamAdapter.h` | Low-level adapter interface |
| `src/qt/src/steam/SteamService.h/.cpp` | Public abstract interface |
| `src/qt/src/steam/AdapterSteamService.h/.cpp` | Service logic on an adapter |
| `src/qt/src/steam/SteamQueryOptions.h/.cpp` | Parses the UI query map |
| `src/qt/src/steam/SteamQueryRunner.h/.cpp` | Query fallback and page merge |
| `src/qt/src/steam/SteamItemMapper.h/.cpp` | Maps to the UI field names |
| `src/qt/src/steam/SteamApi.h/.cpp` | Runtime loader for `libsteam_api.so` (Steam headers, private) |
| `src/qt/src/steam/FakeAdapter.h/.cpp` | Test and UI-dev adapter |
| `src/qt/src/steam/FakeSteamService.h/.cpp` | Fake service |
| `src/qt/src/steam/SteamworksAdapter.h/.cpp` | Real adapter (flat API, manual dispatch) |
| `src/qt/src/steam/SteamworksService.h/.cpp` | Real service wrapper |
| `src/qt/tests/steam/tst_steam_query.cpp` | Fallback order, page merge, error skip |
| `src/qt/tests/steam/tst_steam_service.cpp` | Kill order, pump idle stop, missing library |
| `src/qt/tests/steam/tst_steam_live.cpp` | Live check against the Steam client (skipped unless `STEAM_LIVE=1`) |

## Result data

Items use the same keys as the Svelte UI today: `publishedfileid`, `result`, `title`, `description`, `tags`, `image`, `preview_url`, `time_created`, `time_updated`, `subscriptions`, `favorites`, `views`. Download and install info use string numbers, as the IPC did.

## Differences from workshopService.ts

- Duplicate item types are removed from the fallback list. The same call is never made twice.
- `_raw` is not returned, and `fileSize` is not set, because the original never set a real value for it.
- Init is retried on each call while unavailable, as in the original.

## Build and test

```sh
cmake -S src/qt/src/steam -B <build-dir>
cmake --build <build-dir> -j2
ctest --test-dir <build-dir> -j1 --output-on-failure
```

The first configure downloads the headers (needs network). Qt 6.5 or newer is required (6.12.1 used for testing).

### Live test

Needs the Steam client running and logged in. It inits, reads page 1 of app 431960, and checks item `3287654481` against the public web API (`curl`):

```sh
STEAM_LIVE=1 <build-dir>/tests/tst_steam_live
```

Without `STEAM_LIVE=1` the test is skipped.
