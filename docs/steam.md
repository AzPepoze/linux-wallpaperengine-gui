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
| `SteamworksAdapter` (real Steamworks calls) | Stub, reports unavailable |

The stub returns `available = false` with the reason `Steamworks SDK headers not vendored yet`.

## Blocker for the real adapter

- The local `steamworks.js` package (0.4.0) ships binaries only: `dist/linux64/libsteam_api.so` and `.node` files. No `steam_api.h` or `isteamugc.h` exist on this machine.
- Valve's public docs (`https://partner.steamgames.com/doc/api/ISteamUGC`) give the struct fields and function signatures, but not these values needed for the layouts:
  - `k_cchPublishedDocumentTitleMax`, `k_cchPublishedDocumentDescriptionMax`, `k_cchTagListMax`, `k_cchFilenameMax`, `k_cchPublishedFileURLMax` (array sizes in `SteamUGCDetails_t`)
  - the callback ID for `SteamUGCQueryCompleted_t`
  - struct packing on Linux
- Unverified: the flat-API accessor version suffix (for example `SteamAPI_SteamUGC_v0xx`). The `.so` exports `SteamAPI_ISteamUGC_*` functions (94 of them), so the names are confirmed, but the version was not checked against docs.
- Redistribution of the Steamworks SDK files: unverified. Nothing from the SDK is copied into the repo.

## Design

- `SteamService` (abstract `QObject`): each async call returns a request id. The result arrives on `requestFinished(requestId, result, error)`. Calls that can answer at once emit before returning.
- `AdapterSteamService`: all logic. It talks to a `SteamAdapter` (plain C++ types, callbacks as `std::function`).
- `SteamworksService` = `AdapterSteamService` + `SteamworksAdapter` (stub today).
- `FakeSteamService` = `AdapterSteamService` + `FakeAdapter` with canned data from `resources/canned_items.json`.
- The callback pump (`QTimer`, 100 ms) runs only while a request is pending or a download is watched. Download progress is polled every 10 ticks and emitted as `downloadProgress`.

## Files

| File | Purpose |
|---|---|
| `src/qt/src/steam/CMakeLists.txt` | Builds static lib `wpe_steam`, adds tests |
| `src/qt/src/steam/SteamConstants.h` | App id, page sizes, query and item fallbacks, state bits |
| `src/qt/src/steam/SteamTypes.h` | Plain item, query, page and result types |
| `src/qt/src/steam/SteamAdapter.h` | Low-level adapter interface |
| `src/qt/src/steam/SteamService.h/.cpp` | Public abstract interface |
| `src/qt/src/steam/AdapterSteamService.h/.cpp` | Service logic on an adapter |
| `src/qt/src/steam/SteamQueryOptions.h/.cpp` | Parses the UI query map |
| `src/qt/src/steam/SteamQueryRunner.h/.cpp` | Query fallback and page merge |
| `src/qt/src/steam/SteamItemMapper.h/.cpp` | Maps to the UI field names |
| `src/qt/src/steam/FakeAdapter.h/.cpp` | Test and UI-dev adapter |
| `src/qt/src/steam/FakeSteamService.h/.cpp` | Fake service |
| `src/qt/src/steam/SteamworksAdapter.h/.cpp` | Stub adapter |
| `src/qt/src/steam/SteamworksService.h/.cpp` | Real service wrapper |
| `src/qt/tests/steam/tst_steam_query.cpp` | Fallback order, page merge, error skip |
| `src/qt/tests/steam/tst_steam_service.cpp` | Kill order, pump idle stop, missing library |

## Result data

Items use the same keys as the Svelte UI today: `publishedfileid`, `result`, `title`, `description`, `tags`, `image`, `preview_url`, `time_created`, `time_updated`, `subscriptions`, `favorites`, `views`. Download and install info use string numbers, as the IPC did.

## Differences from workshopService.ts

- Duplicate item types are removed from the fallback list. The same call is never made twice.
- `_raw` is not returned, and `fileSize` is not set, because the original never set a real value for it.
- Init is retried on each call while unavailable, as in the original.

## Build and test

```sh
cmake -S src/qt/src/steam -B <build-dir>
cmake --build <build-dir> -j
ctest --test-dir <build-dir> --output-on-failure
```

Qt 6.5 or newer is required (6.12.1 used for testing).
