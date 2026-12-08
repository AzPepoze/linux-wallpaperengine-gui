# Chromium/Blink animated images vs Qt 6.12 QML — what transfers, what does not

Checked Dec 2026. Versions/dates noted per claim; 2014 Chromium docs flagged where RenderingNG/Viz superseded them.

## 1. Blink pipeline: decode, cache, scheduling, textures

### Takeaway
Chromium decodes animated frames off the Blink main thread as dependent tasks of tile rasterization into budget-managed decoded-image caches, and advances frames on the compositor thread via `ImageAnimationController` — only for images with an interested driver on the active tree. This machinery is the part Qt does not provide.

### Cited Findings
- cc is "responsible for rasterizing and decoding and animating images from the painted input into gpu textures" and handles scroll/pinch "without involving Blink"; multithreaded mode exists because Blink's main thread "can be quite busy" — [How cc Works](https://chromium.googlesource.com/chromium/src/+/HEAD/docs/how_cc_works.md)
- On commit cc "determines which parts of each Layer are visible and proceeds to decode images and raster content"; once ready it activates the tree and draws — [How cc Works](https://chromium.googlesource.com/chromium/src/+/HEAD/docs/how_cc_works.md)
- "Each decode receives its own dependent task in the task graph. There is a separate decode cache for software raster vs gpu raster. The SoftwareImageDecodeCache manages decode, scale, and color correction, whereas the GpuImageDecodeCache also uploads those textures to the gpu process, storing them in gpu discardable memory" — [How cc Works](https://chromium.googlesource.com/chromium/src/+/HEAD/docs/how_cc_works.md)
- Task graphs run across worker threads; not-yet-started tasks are cancelled by rescheduling a graph without them, started tasks cannot be cancelled; GPU raster is one worker (context lock) "although image decoding can proceed in parallel on other threads" — [How cc Works](https://chromium.googlesource.com/chromium/src/+/HEAD/docs/how_cc_works.md)
- TileManager also tasks "offscreen images to decode", and PrepareTiles "kicks off any dependent image decodes for images that need to be decoded for the raster" — [cc/README](https://chromium.googlesource.com/chromium/src/+/HEAD/cc/README.md)
- Modern settings carry an explicit byte budget: `decoded_image_working_set_budget_bytes = ImageDecodeCacheUtils::GetWorkingSetBytesForImageDecode(for_renderer=false)`, a 1 MiB deferred-decode (checkerboard) threshold, and `enable_image_animation_resync` — [layer_tree_settings.h](https://chromium.googlesource.com/chromium/src/+/main/cc/trees/layer_tree_settings.h)
- GpuImageDecodeCache: decoded and uploaded data share one entry; CPU data in software discardable memory "only locked for short periods (until upload completes)", GPU data in GPU discardable memory — [gpu_image_decode_cache.h](https://chromium.googlesource.com/chromium/src/+/master/cc/tiles/gpu_image_decode_cache.h)
- Software decode allocations likewise use discardable memory (`AllocateLockedDiscardableMemoryWithRetryOrDie`) — [software_image_decode_cache_utils.cc, Chromium 153](https://raw.githubusercontent.com/chromium/chromium/153.0.8010.12/cc/tiles/software_image_decode_cache_utils.cc)
- Older secondary summary (Addy Osmani gist, undated): Blink decodes off-main-thread for `<img>`/CSS images ("deferred decoding"), but decode "remains on the critical path for presenting a frame… can still cause animation jank"; `HTMLImageElement.decode()` and `createImageBitmap` are the async escapes; canvas `drawImage` still sync — [Image Decoding in Blink](https://gist.github.com/addyosmani/ffa9706d8d354e5354a33ac9f17e9689)
- `ImageAnimationController` (cc, current main): "responsible for tracking state for ticking image animations in the compositor"; tracks frame index per PaintImage, advances "each time a new sync tree is created"; "An animation is paused if there are no animation drivers (i.e. PictureLayerImpls) interested in animating it"; "only advanced on the sync tree… the image update is atomic" — [image_animation_controller.h](https://chromium.googlesource.com/chromium/src/+/main/cc/trees/image_animation_controller.h)
- Same header: `UpdateStateFromDrivers` is called on visibility change — "we would pause offscreen animations"; delegate callbacks `RequestBeginFrameForAnimatedImages`/`RequestInvalidationForAnimatedImages`; animations faster than refresh "might skip frames to maintain display speed" (`next_desired_frame_time` can be in the past) — [image_animation_controller.h](https://chromium.googlesource.com/chromium/src/+/main/cc/trees/image_animation_controller.h)
- Frames reach the screen as GPU texture tiles inside CompositorFrames/RenderPasses/DrawQuads sent via CompositorFrameSink to Viz's SurfaceAggregator; scrolling shifts existing tile quads, "only occasionally a new tile would need to be rasterized" — [RenderingNG data structures](https://developer.chrome.com/docs/chromium/renderingng-data-structures)
- Directly-composited single-image layers get special raster-scale logic (fixed scales so scaling is performant; default scale = intrinsic size adjusted toward ideal) — [How cc Works](https://chromium.googlesource.com/chromium/src/+/HEAD/docs/how_cc_works.md)

### Inferences
- NOT portable: pending/active/recycle trees, compositor-thread BeginFrame clock, Viz aggregation, GPU-process discardable textures, TileManager task graphs — these are browser-process-model architecture, not app policy.
- Transferable policy core: (a) decode is a prioritized, cancellable-before-start task keyed to visibility/distance-to-viewport, (b) decoded frames live in a byte-budgeted cache (discardable = evictable under pressure), (c) one controller advances all images against one clock and skips/resyncs instead of blocking.

### Gaps
- Exact current class name "DecodedImageGenerator" not verified in fetched sources; current headers use `PaintImage`/`PaintImageGenerator` + `*ImageDecodeCache`. Treat the historical name as unverified for Dec 2026 main.
- Old explicit budgets (96 MiB GPU / 128 MiB software) appear only in an old codereview diff of layer_tree_settings; current main computes the budget via `ImageDecodeCacheUtils` — exact current numbers not verified here.

## 2. Throttling policies and Qt analogs

### Takeaway
Chromium pauses offscreen/hidden animated images centrally (driver interest + visibility), skips frames when behind, and exposes `prefers-reduced-motion` for sites to honor. Qt has no per-item IntersectionObserver or visibility-driven pause: the app must compute viewport intersection itself (`visibleArea`/`contentY` + delegate geometry) and drive `playing`/`paused`, plus window exposure via `isExposed()`.

### Cited Findings
- Offscreen pause is built into the controller: no interested `PictureLayerImpl` driver ⇒ paused; visibility change ⇒ "pause offscreen animations" — [image_animation_controller.h](https://chromium.googlesource.com/chromium/src/+/main/cc/trees/image_animation_controller.h)
- Web platform analogs: IntersectionObserver "asynchronously observe[s] changes in the intersection of a target element with an ancestor element or with a top-level document's viewport" — [MDN IntersectionObserver](https://developer.mozilla.org/en-US/docs/Web/API/IntersectionObserver); RenderingNG property trees are used for "Measuring IntersectionObserver geometry" and "Avoiding work for offscreen elements and GPU texture tiles" — [RenderingNG data structures](https://developer.chrome.com/docs/chromium/renderingng-data-structures)
- Page Visibility: MDN's timing guidance pairs IntersectionObserver with the `visibilitychange` event for hidden documents — [MDN Timing element visibility](https://developer.mozilla.org/en-US/docs/Web/API/Intersection_Observer_API/Timing_element_visibility)
- Frame skipping/resync: header comments above (skip to maintain display speed; `enable_image_animation_resync` resets "to avoid skipping many frames" — [layer_tree_settings.h](https://chromium.googlesource.com/chromium/src/+/main/cc/trees/layer_tree_settings.h)); flag description in search excerpt: "Resumes animated images from the last frame drawn rather than attempt to catch up" — [flag_descriptions.cc](https://chromium.googlesource.com/chromium/src/+/refs/heads/main/chrome/browser/flag_descriptions.cc) (treat flag text as secondary, excerpt-only)
- `prefers-reduced-motion`: web.dev recommends serving the static image when it does not match `no-preference` via `<picture media="(prefers-reduced-motion: no-preference)">` — [web.dev prefers-reduced-motion](https://github.com/GoogleChrome/web.dev/blob/main/src/site/content/en/blog/prefers-reduced-motion/index.md)
- Chromium issue 40887521 shows the OS setting is exposed to web content but users still ask for a browser-level switch because animated GIFs keep animating ("disable animations in their window manager, but keep seeing animations in their browsers") — [Chromium issue 40887521](https://issues.chromium.org/issues/40887521). Secondary summary (2017, gHacks): Chrome's Animation Policy enforces pause on GIF/WebP/PNG/SVG images, while reduced-motion alone leaves animated images running — [gHacks](https://www.ghacks.net/2017/06/27/how-to-block-animated-images-in-google-chrome)
- Qt window analog exists: `QWindow::isExposed()` — "You may use this event to limit expensive operations such as animations to only run when the window is exposed"; on systems without exposure notifications it falls back to `isVisible()` — [QWindow](https://doc.qt.io/qt-6/qwindow.html)
- Qt viewport analogs: `Flickable.visibleArea.{xPosition,yPosition,widthRatio,heightRatio}` describe "position and size of the currently viewed area"; `contentY` is the surface coordinate at top-left — [Flickable (Qt 6.12)](https://doc.qt.io/qt-6/qml-qtquick-flickable.html). No IntersectionObserver-like per-item intersection API was found in Qt 6.12 docs searched.

### Inferences
- Transferable: pause when (window not exposed) OR (delegate rect ∩ visible rect(+margin) = ∅) OR (view flicking/moving) OR (reduced-motion setting on) OR (concurrency cap reached). All are computable in QML from `visibleArea`/`contentY`+cell geometry; none is automatic for `AnimatedImage.playing` (defaults true — §6).
- NOT portable: Chromium's driver-interest pause is automatic because the compositor owns visibility; in Qt the scene graph discards obscured primitives for draw (§6) but does not stop `QMovie` timers.

### Gaps
- No primary source found for a battery/power-saver heuristic that pauses animated *images* specifically (power saver throttling of timers/rAF is documented generally, not tied here to GIF frames). Mark unverified.
- No Qt 6.12 `prefers-reduced-motion` equivalent API verified (e.g. via QSettings/DesktopEnvironment); app-level setting only.

## 3. Compositor-driven scrolling vs main-thread scrolling

### Takeaway
Chromium scrolls the already-rasterized active tree on the impl/compositor thread without consulting Blink ("fast scrolls"); raster/decode for new areas happens in parallel on a pending tree and only activates when ready. Animated images force only localized tile re-rasters. Qt's threaded render loop is not this: there is one scene graph, synchronized from the GUI thread through a blocking sync step each frame.

### Cited Findings
- "We can draw the impl tree anytime, even while the main thread is blocked"; input is routed to the impl thread first so "we can scroll and redraw the tree without ever consulting the main thread" — [Compositor Thread Architecture](https://www.chromium.org/developers/design-documents/compositor-thread-architecture/)
- Fallback exists: scrolls hitting non-impl-scrollable areas post to main thread — impl-side = "fast scrolls", main-thread = "slow scrolls" — [Compositor Thread Architecture](https://www.chromium.org/developers/design-documents/compositor-thread-architecture/)
- Pending/active split (2014 doc, see Gaps): active tree keeps drawing while pending rasterizes; pending activates only when visible high-res content is ready (low-res activation preferred over blank); scrolling past recorded area can checkerboard — [GPU Accelerated Compositing in Chrome](https://chromium.org/developers/design-documents/gpu-accelerated-compositing-in-chrome)
- "cc also handles all animation of animated gifs… they generate a new pending tree (initiated by the compositor thread instead of the main thread) with some raster invalidations and then re-raster tiles that are covered by that gif" — [How cc Works](https://chromium.googlesource.com/chromium/src/+/HEAD/docs/how_cc_works.md)
- Tile prioritization/memory: compositor allocates tiles by descending priority (visibility, distance from viewport, animating layer, velocity toward tile) until budget hit; per-tile painting via recorded SkPicture, SHM upload avoiding copies — [Compositor Thread Architecture](https://www.chromium.org/developers/design-documents/compositor-thread-architecture/); raster workers replay recordings, tiles ~256×256 software / viewport×¼-height GPU (How cc Works) — [How cc Works](https://chromium.googlesource.com/chromium/src/+/HEAD/docs/how_cc_works.md)
- Interest/skewport pre-raster: `tiling_interest_area_padding`, `max_pre_raster_distance_in_screen_pixels=1000`, skewport extrapolation so tiles raster ahead of scroll direction — [layer_tree_settings.h](https://chromium.googlesource.com/chromium/src/+/main/cc/trees/layer_tree_settings.h)
- Current picture (RenderingNG): viewport divided into GPU texture tiles; on scroll existing tiles shift, new tile rastered only when new content enters; Aggregation can drop offscreen work — [RenderingNG data structures](https://developer.chrome.com/docs/chromium/renderingng-data-structures); compositor thread "processes input events, performs scrolling and animations… coordinates image decodes… and raster tasks" — [RenderingNG architecture](https://developer.chrome.com/docs/chromium/renderingng-architecture)
- Qt contrast: threaded loop steps put a GUI-thread block around sync — render thread initiates block, GUI does `updatePolish`, `beforeSynchronizing`, then "Synchronization of the QML state into the scene graph… calling updatePaintNode() on all items that have changed" before GUI is released — [Qt Quick Scene Graph](https://doc.qt.io/qt-6/qtquick-visualcanvas-scenegraph.html)

### Inferences
- Why Chromium scrolling doesn't stall on decode: scroll = transform change on active tree (GPU quads move); decode = pending-tree worker task; only activation waits, and stale/low-res tiles are acceptable interim displays.
- Qt jank mechanism for ~200 playing cards: every frame each playing `AnimatedImage` changes its texture ⇒ dirty node ⇒ GUI-thread sync + render-thread handoff, multiplied by concurrent QMovies; `Flickable.contentY` changes also re-sync transforms on the GUI thread. No pending-tree decoupling to hide this.
- NOT portable: two-tree commit/activation, impl-thread input interception, checkerboarding contract, GPU-process texture ownership.

### Gaps
- The 2014 GPU-compositing doc predates RenderingNG/Viz (class names changed, trees now in Viz client process — see [cc/README](https://chromium.googlesource.com/chromium/src/+/HEAD/cc/README.md)); principles cited above are corroborated by current How-cc-Works/RenderingNG pages, exact 2014 mechanisms (e.g. tile sizes) should be treated as historical.

## 4. Electron/Svelte `<img>` relevance — what the browser gave for free

### Takeaway
A Svelte `<img>` grid inherited the entire §1–§3 pipeline (Blink raster-decode, cc controller, Viz) with zero app code. Electron even exposes a global image-animation policy. Qt's `AnimatedImage` gives only a per-item `QMovie`; concurrency, visibility, caching policy are the app's job.

### Cited Findings
- Electron added `imageAnimationPolicy` web preference + `webContents.setImageAnimationPolicy()` "for apps that need to enable/disable animations for accessibility or performance reasons" (PR #29095, merged Jun 2021) — [Electron PR 29095](https://github.com/electron/electron/pull/29095)
- Current Electron docs note the policy "only affects new images, existing images that are currently being animated are unaffected. This is a known limitation in Chromium" — [Electron webContents](https://www.electronjs.org/docs/latest/api/web-contents)
- Electron `BrowserWindow` also exposes `backgroundThrottling` "whether to throttle animations and timers" (search excerpt of BrowserWindow docs) — [Electron BrowserWindow](https://electronjs.org/docs/latest/api/browser-window)
- Qt equivalent surface is per-item only: `playing` (default true), `paused`, `speed`, `currentFrame`, `frameCount`, `sourceSize`, `cache`; since 6.12 also `loops`, `finishBehavior`, `finished` — [AnimatedImage (Qt 6.12)](https://doc.qt.io/qt-6/qml-qtquick-animatedimage.html). No global animation policy in docs searched.
- Qt internals: `QQuickAnimatedImage` holds a `QMovie` per item and a per-frame `QQuickPixmap` map (`frameMap`); with cache it reuses `QQuickPixmap` cache entries keyed `quickanimatedimage://<file>#<w>x<h>#<frame>` — [qquickanimatedimage.cpp](https://codebrowser.dev/qt6/qtdeclarative/src/quick/items/qquickanimatedimage.cpp.html)

### Inferences
- "Browser-native GIF animation for free" = Blink decode-on-raster-workers + cc `ImageAnimationController` driver-interest pause + tile budget/checkerboard + GPU-process textures, all triggered by simply placing `<img>`. Removing Electron removed the compositor, not just the markup.
- Transferable from Electron: a single app-level policy switch (e.g. "animate: never/visible-only/hover-only/max-N") applied globally — implementable as a singleton QML/C++ setting bound into delegates.

### Gaps
- Steam client internals were not sourced (no reliable primary source fetched on CEF version/configuration); do not extrapolate Steam specifics beyond "Chromium-derived clients ship the same Blink/cc pipeline" as inference only.
- Whether `<img loading=lazy>`/decoding hints were used in the prior Svelte app is app-local, not verified here.

## 5. Transferable checklist for a Qt app (+ prior art)

### Takeaway
Every *policy* in Chromium's pipeline is implementable in Qt/C++ — shared byte-budgeted frame cache, decode-ahead only near viewport, play-only-visible with a concurrency cap, frame-skip/resync, pause-during-flick, idle pre-decode. None is provided by `AnimatedImage` itself; KDE prior art shows the play-one pattern, GridView shows decode-ahead-by-delegate patterns.

### Cited Findings (checklist item → evidence/mechanism)
- **Shared decoded cache with byte budget:** Chromium model is §1 caches. Qt today: docs warn "When animated images are cached, every frame of the animation will be cached. Set cache to false if you are playing a long or large animation and you want to conserve memory" — [AnimatedImage (Qt 6.12)](https://doc.qt.io/qt-6/qml-qtquick-animatedimage.html); forum reports cache=true ⇒ "gonna eat up gigabytes of my RAM… cache false ⇒ lagging crazy" (anecdote, treat as user report) — [Qt Forum](https://forum.qt.io/topic/121489/animatedimage-optimization). `sourceSize` caps cached-frame pixels (docs, same URL). Action: own C++ cache keyed (url,sourceSize), LRU by bytes, evict whole animations first.
- **Decode-ahead nearby only:** `GridView.cacheBuffer` "may keep as many delegates instantiated as will fit within the buffer… created asynchronously… delegates outside the visible area are not painted"; `displayMarginBeginning/End` create extra delegates beyond view — [GridView (Qt 6.12)](https://doc.qt.io/qt-6/qml-qtquick-gridview.html). Chromium analog: interest-area padding + skewport (§3).
- **Play only visible / cap concurrency / pause during flicks:** no Qt auto-pause (§2); compute from `visibleArea`/`contentY` — [Flickable](https://doc.qt.io/qt-6/qml-qtquick-flickable.html); window gate via `isExposed()` — [QWindow](https://doc.qt.io/qt-6/qwindow.html). Prior art: KDE Dolphin animates GIFs only in the single-item information-panel preview (D23538, 2019: "Adds the capability to view animated images on the preview… keeps the size default transition… before starting") — [D23538](https://phabricator.kde.org/D23538); i.e. cap=1, play-on-focus pattern in a shipping Qt app.
- **Skip frames, don't block:** Chromium resync/skip (§1–2). Qt levers: `paused`+programmatic `currentFrame` control, `speed` — [AnimatedImage](https://doc.qt.io/qt-6/qml-qtquick-animatedimage.html); a custom player should jump to frame-at-time(t), never decode sequentially to catch up.
- **Pre-decode during idle / async stills:** `QQuickImageProvider` with `asynchronous:true` runs in "a low priority thread"; `ForceAsynchronousImageLoading` forces it; non-ImageResponse providers are single-thread-per-engine (slow one blocks others) so Qt advises `QQuickAsyncImageProvider` + own `QThreadPool` — [QQuickImageProvider](https://doc.qt.io/qt-6/qquickimageprovider.html). Note: `AnimatedImage` is "not compatible with QQuickImageProvider" (AnimatedImage docs) ⇒ custom item/provider needed for animated path.
- **First-frame/static fallback:** serve still `Image` (async) until animation is admitted by policy; Chromium web analog is the `prefers-reduced-motion` `<picture>` pattern (§2) — [web.dev](https://github.com/GoogleChrome/web.dev/blob/main/src/site/content/en/blog/prefers-reduced-motion/index.md)

### Inferences
- Minimal viable policy set for ~200 cards @170px: visible-only play ∩ not-flicking ∩ window-exposed, cap concurrent decodes (small QThreadPool), cap concurrent plays (e.g. 1 hovered + visible row?), byte-budgeted frame cache keyed by 170px sourceSize, pre-decode first frames for cacheBuffer delegates only.
- Delegate recycling matters: `GridView.reuseItems` + `onPooled` ("pause ongoing timers or animations… free up resources") — [GridView](https://doc.qt.io/qt-6/qml-qtquick-gridview.html).

### Gaps
- No sourced prior art found for a Qt/QML *grid* with many simultaneously playing GIFs (media players/game launchers): KDE evidence is single-preview only; Dolphin hover video-thumbnail animation is reported dropped/resource-intensive in a 2025 forum thread (anecdotal, conflicting reports in-thread) — [KDE Discuss](https://discuss.kde.org/t/dolphin-video-animated-previews/39668). State as "no reliable grid prior art found", not "impossible".

## 6. Qt-side equivalents that already exist (and their limits)

### Takeaway
Qt 6.12 already has a threaded render loop, a retained scene graph with batching/obscured-discard, QRhi with per-window threading guidance, async image providers, and view-level delegate buffering — but no pending/active tree, no schedulable tile raster, and no animation controller. `layer.enabled` helps static card chrome, not the animated texture itself.

### Cited Findings
- Threaded loop: scene graph "can be manipulated and rendered independently of the state of the items… rendered on a dedicated render thread while the GUI thread is preparing the next frame"; threaded is default on many configs (Windows D3D11/OpenGL, Linux excl. llvmpipe, macOS Metal, mobile, Vulkan); force with `QSG_RENDER_LOOP=threaded`; GUI block during sync (steps 2–7) — [Qt Quick Scene Graph](https://doc.qt.io/qt-6/qtquick-visualcanvas-scenegraph.html)
- Batching: scene graph reorganizes primitives (10 items × bg/icon/text: 30 draw calls → 3) and discards obscured primitives — [Qt Quick Scene Graph](https://doc.qt.io/qt-6/qtquick-visualcanvas-scenegraph.html)
- Animation driving: threaded loop installs GUI + render-thread animation drivers advanced during frame prep (vsync-synced); falls back to timers with no/multiple windows or broken vsync; `QSG_USE_SIMPLE_ANIMATION_DRIVER` since 6.5 — [Qt Quick Scene Graph](https://doc.qt.io/qt-6/qtquick-visualcanvas-scenegraph.html). Note `AnimatedImage`/`QMovie` frame advance is GUI-thread item state, not a render-thread Animator.
- QRhi: semi-public since 6.6, same abstraction the scene graph uses; `QQuickWindow::rhi()` since 6.6 — [Scene Graph](https://doc.qt.io/qt-6/qtquick-visualcanvas-scenegraph.html), [QQuickWindow](https://doc.qt.io/qt-6/qquickwindow.html); QRhi docs advise dedicated thread+instance per window to avoid throttling issues — [QRhi](https://doc.qt.io/qt-6/qrhi.html)
- `layer.enabled`: subtree rendered to offscreen surface "cached until it is changed"; GPU memory = `width×height×4`, "large layers should be used with care" — [Item (Qt 6.12)](https://doc.qt.io/qt-6/qml-qtquick-item.html)
- Async images: §5 provider findings — [QQuickImageProvider](https://doc.qt.io/qt-6/qquickimageprovider.html); provider results auto-cached unless `cache:false`.
- Diagnostics: `qt.scenegraph.time.{renderloop,texture,renderer}`, `qt.scenegraph.general` logging — [Qt Quick Scene Graph](https://doc.qt.io/qt-6/qtquick-visualcanvas-scenegraph.html)

### Inferences
- Use threaded loop (default) + logging to prove where time goes; expect GUI sync block to scale with #dirty animated items — hence policy caps in §5 are the lever, not render-loop choice.
- `layer.enabled` on the delegate root would re-render the FBO whenever the GIF frame changes (no savings for the image) but can flatten static overlays (badges, text, selection ring) so scroll transform changes don't re-sync them individually. Trade-off must be measured; memory cost is per pooled delegate.
- A custom C++ item (own QThreadPool decode + frame cache + `QSGTexture` upload in `updatePaintNode`) is the closest Qt analog to cc's split: decode workers ≈ raster workers, `updatePaintNode` sync ≈ commit. It still lacks pending/active activation and impl-thread scroll.

### Gaps
- Qt docs searched do not specify `QMovie`/`QQuickAnimatedImage` decode threading internally beyond the QMovie-per-item source (§4); whether first-frame decode is async for `AnimatedImage` specifically was not verified in Qt 6.12 docs — check source/probe before assuming.
- No Qt API for global byte budget on the internal pixmap cache verified in searched docs; `QPixmapCache` limits are C++/Widgets-facing and unverified for QML `AnimatedImage` frames here.
- Occlusion: scene-graph "discarding obscured primitives" is draw-time; no per-item exposed/occluded signal for QML found.

## Bottom line (for the report writer)
- **Cannot get in Qt:** cc pending/active trees + activation, impl-thread scroll/animation, Viz aggregation, GPU-process discardable textures, TileManager priority/budget/task-graph decode, automatic driver-interest pause. These are browser architecture, present free in Electron/Svelte `<img>`.
- **Can implement in Qt/QML/C++:** byte-budgeted shared frame cache (sourceSize-capped), decode-ahead only within cacheBuffer/visible±margin, play-only-visible ∩ not-flicking ∩ exposed with concurrency caps, skip-to-time frame selection, idle pre-decode via async provider/QThreadPool, still-first-frame fallback, global animate-policy singleton (Electron `imageAnimationPolicy` analog), KDE-style play-one-on-hover as the conservative end.
- **Already in Qt, underused:** threaded render loop + scenegraph logging, GridView `cacheBuffer`/`reuseItems`/`onPooled`, `Flickable.visibleArea`, `QWindow.isExposed()`, QRhi per-window threading, `layer.enabled` for static chrome only.





