# Custom C++ QML items for animated GIF previews in Qt 6.12

Scope note: Linux/Wayland desktop, virtualized grid (~200 cards, 170px), Qt 6.12, Go backend can emit new artifacts. "Documented" = Qt 6.12 (or stated version) docs. "Anecdote/older" = forum/blog/GitHub, dated where known. All effort figures are researcher inferences, not sourced facts.

## Custom QQuickItem + QSGImageNode/QSGSimpleTextureNode playing pre-decoded frames

### Takeaway
This is the documented custom-content path (`updatePaintNode()` sync point, texture created/replaced there, decode elsewhere), but Qt 6.12 steers new code to `QSGImageNode` via `QQuickWindow::createImageNode()` over standalone `QSGSimpleTextureNode`; per-frame `QImage -> QSGTexture` upload is exactly the cost the atlas approach avoids, so this design only wins if textures are created once per decoded frame set / atlas, not recreated every displayed frame.

### Cited Findings
- Documented: custom items add scene-graph content by subclassing `QQuickItem::updatePaintNode()` and setting `ItemHasContents`; QSG* interaction must happen exclusively on the render thread, primarily in `updatePaintNode()` — [Qt 6.12 Scene Graph](https://doc.qt.io/qt-6.12/qtquick-visualcanvas-scenegraph.html).
- Documented: in the threaded render loop the GUI thread blocks during sync while `updatePaintNode()` runs on the render thread; Linux uses threaded by default (except Mesa llvmpipe), forceable with `QSG_RENDER_LOOP=threaded` — [Qt 6.12 Scene Graph](https://doc.qt.io/qt-6.12/qtquick-visualcanvas-scenegraph.html).
- Documented (6.12): `QSGSimpleTextureNode` "is only functional when running with the default or software backends"; prefer `QSGImageNode` via `QQuickWindow::createImageNode()` — [QSGSimpleTextureNode 6.12](https://doc.qt.io/qt-6.12/qsgsimpletexturenode.html); `createImageNode()` is described as the cross-backend alternative to constructing `QSGSimpleTextureNode` directly — [QQuickWindow 6.12](https://doc.qt.io/qt-6.12/qquickwindow.html).
- Documented: texture creation is `window()->createTextureFromImage(image, options)` (from any frame `QImage`), caller must delete the returned `QSGTexture` on the render thread (node destructor / `deleteLater()` if it has render-thread affinity) or enable node ownership; can be called from main or render thread; `TextureCanUseAtlas` lets the engine place it in an atlas, `TextureHasMipmaps` enables mipmap filtering — [QQuickWindow 6.12](https://doc.qt.io/qt-6.12/qquickwindow.html).
- Documented pattern (Qt example): subclass `QQuickItem`, `QML_ELEMENT`, `setFlag(ItemHasContents,true)`, reuse/cast `oldNode` in later calls, set `OwnsGeometry/OwnsMaterial`, `markDirty()` on changed vertices, never retain `QSGNode*` in the item because it may live on another thread — [Custom Geometry example](https://doc.qt.io/qt-6/qtquick-scenegraph-customgeometry-example.html).
- Older real-world example (2020-01-29, Qt 5 era, still the canonical shape): `QQuickItem::updatePaintNode()` + `QSGSimpleTextureNode` + `createTextureFromImage(m_image)` + `setOwnsTexture(true)` + `setRect(boundingRect())` per new image; author notes QImage->texture conversion remains "too heavy" for a 60fps pump and suggests avoiding QImage entirely for full GPU optimization — [Tobias Marciszko, Custom drawing in QML](https://tobiasmarciszko.github.io/custom-drawing-in-qml/).
- Anecdote (Qt Forum, texture lifetime): deleting the old texture synchronously in `updatePaintNode` crashed; working fix was `setOwnsTexture(true)` (or `deleteLater()`), and storing the `QImage` by value not pointer — [Qt Forum 159223](https://forum.qt.io/topic/159223/what-s-the-best-way-to-derive-a-quickitem-and-avoid-memory-leaks-just-to-display-a-qimage).
- Documented threading basis for off-GUI decode: `QImage` is implicitly shared, fully reentrant, atomically refcounted; a thread's own local copy is safe, sharing one instance across threads needs locking / queued signals-slots — [Thread Support in Qt Modules](https://doc.qt.io/qt-6/threads-modules.html). `QPainter` may paint into separate `QImage`s on multiple threads, never the same device concurrently — [Thread Support in Qt Modules](https://doc.qt.io/qt-6/threads-modules.html).
- No maintained, purpose-built open-source "QQuickItem animated GIF player" was found in searches ("QQuickItem animated gif", "QMovie QQuickItem github"); hits were Qt-forum snippets, the Tobias blog above, and widget-era `QMovie` on `QLabel` examples — [Qt Forum 159223](https://forum.qt.io/topic/159223/what-s-the-best-way-to-derive-a-quickitem-and-avoid-memory-leaks-just-to-display-a-qimage); [Tobias Marciszko](https://tobiasmarciszko.github.io/custom-drawing-in-qml/).

### Inferences
- Workable threading split: worker thread(s) decode pre-processed GIF (or Go-emitted frame strip) into `QImage` frames + delays, hand a refcounted frame-set to the GUI thread via queued signal; GUI item only flips an index and calls `update()`; `updatePaintNode()` (render thread) binds the pre-created texture for the current frame. Creating a fresh `QSGTexture` per displayed frame reintroduces per-frame upload (the same class of cost as `AnimatedImage`), so cache one `QSGTexture` per frame, or one atlas texture (next section).
- Frame-advance cost in this design is a timer/FrameAnimation index change + `DirtyMaterial`/texture swap on sync, not a re-upload — provided textures persist for the delegate's lifetime and are freed via node ownership / `releaseResources()` on recycle.
- Risks concentrates in lifetime (texture deletion thread, node ownership, `window()` null before scene-graph init — documented: `createTextureFromImage` returns 0 if scene graph not initialized) [QQuickWindow 6.12](https://doc.qt.io/qt-6.12/qquickwindow.html), not in rendering.

### Gaps
- No benchmarked, maintained GIF-specific QQuickItem implementation was found to copy; expect to write and maintain this item. Whether `QSGImageNode` created via `createImageNode()` batches as well as Qt Quick's internal atlas-backed `Image` nodes is undocumented in sources found.

## Sprite-sheet / atlas approach (one texture, sub-rectangle per frame)

### Takeaway
Best cost/benefit for this use case if the Go backend can emit a uniform grid strip + timing: one texture upload per preview, per-frame work is only a UV/source-rect change, and Qt already ships this model twice over — pure-QML `AnimatedSprite` for fixed-rate grids, and `QSGImageNode::setSourceRect()` for arbitrary rects/delays in a custom item.

### Cited Findings
- Documented: `AnimatedSprite` plays multiple frames from one image file with `frameWidth/frameHeight/frameCount` and uniform `frameDuration` or `frameRate`; `frameSync` advances one frame per rendered frame instead of by elapsed time; `interpolate` defaults to `true` (blends frames) and must be set `false` for GIF-like playback; `paused/running/advance()` allow manual control — [AnimatedSprite](https://doc.qt.io/qt-6/qml-qtquick-animatedsprite.html).
- Documented: `AnimatedSprite` assumes a single row or contiguous wrapping rows of equal rectangular frames starting at `frameX/frameY`; it does not define per-frame rects or per-frame delays (unlike variable GIF timing), and unlike `SpriteSequence` it encapsulates one animation — [AnimatedSprite](https://doc.qt.io/qt-6/qml-qtquick-animatedsprite.html).
- Documented for custom items: `QSGImageNode::setSourceRect(rect)` shows the sub-region of the texture starting at (x,y,w,h) relative to `QSGTexture::textureSize`, independent of the destination `setRect()`; node exposes `filtering`, `mipmapFiltering`, `ownsTexture`, `setTexture` — [QSGImageNode 6.12](https://doc.qt.io/qt-6.12/qsgimagenode.html).
- Documented: `QQuickWindow::createTextureFromImage(..., TextureCanUseAtlas)` may place an image into a texture atlas managed by the engine — [QQuickWindow 6.12](https://doc.qt.io/qt-6.12/qquickwindow.html). This is Qt allocating many small images into one atlas, distinct from you packing GIF frames into one image yourself.
- Documented animation clock with real dt: `FrameAnimation` (since Qt 6.4) triggers per animation frame with `frameTime`/`elapsedTime` in seconds and is explicitly recommended over a 16ms `Timer` for custom per-frame work — [FrameAnimation](https://doc.qt.io/qt-6/qml-qtquick-frameanimation.html); [Qt blog, 2022-08-19](https://www.qt.io/blog/new-in-qt-6.4-frameanimation-element).
- Baseline being replaced, documented: `AnimatedImage` is QMovie-based; "When animated images are cached, every frame of the animation will be cached"; `sourceSize` caps cached pixels but changing it reloads the source; `cache:false` is advised for long/large animations to save memory — [AnimatedImage 6.12](https://doc.qt.io/qt-6/qml-qtquick-animatedimage.html).
- Anecdote (Qt Forum): with `AnimatedImage` cache on, memory "eat[s] up gigabytes"; with cache off, "lagging crazy" — user report, undated in fetched thread, consistent with the documented every-frame-cached behaviour — [Qt Forum 121489](https://forum.qt.io/topic/121489/animatedimage-optimization/2).
- Anecdote (Qt Forum, QMovie stutter): a poster links a bug report that `AnimatedImage` timing depends on frame load time vs declared delay — [Qt Forum 162910](https://forum.qt.io/topic/162910/could-you-maybe-vote-on-this-issue-so-that-the-devs-could-see-and-investigate-stuttering-with-qmovie-and-the-animatedimage-qml-type/15).
- Prior art is thin: KDE Plasma animated-GIF wallpaper add-ons found (dark-eye, nhanb/nerdyweekly) are QML wallpaper packages whose README describes `contents/ui/BackgroundComponent.qml` as the display logic; their code was not inspected in this pass — [dark-eye/com.darkeye.animatedImage](https://github.com/dark-eye/com.darkeye.animatedImage); [nhanb/com.nerdyweekly.animated](https://github.com/nhanb/com.nerdyweekly.animated). Search also returned StackOverflow comparing `AnimatedSprite` vs `AnimatedImage` (converting sprite sheet <-> GIF is "not that much harder") — [StackOverflow 45058148](https://stackoverflow.com/questions/45058148/animatedsprite-vs-animatedimage-in-qml).

### Inferences
- Go-side fit is clean: resample each preview to a constant frame duration (e.g. quantize GIF delays to a fixed tick, drop/duplicate frames), pack frames into a grid strip (PNG/WebP), emit `{frameW, frameH, cols, delays[] or fixedDelayMs, posterFrame}`. Then either (a) zero-C++ path: `AnimatedSprite { interpolate:false, frameSync:false }`, or (b) small custom item advancing `setSourceRect` from a `FrameAnimation` accumulator — (b) additionally supports variable delays and arbitrary rects.
- Memory math (inference): one 170px card at DPR 2 = 340x340 RGBA ≈ 0.46MB/frame; a 100-frame loop kept as separate textures ≈ 46MB/wallpaper, while an atlas strip holds exactly the same pixels once plus padding — the saving vs `AnimatedImage` is avoiding re-decode/re-upload on recycle and per-frame texture churn, not raw pixel count. Only visible cards' strips should be resident.
- Scroll jank mechanism removed: no decode, no `QImage` conversion, no texture creation on the scroll path; recycling a delegate only rebinds a source rect.

### Gaps
- No sourced benchmark comparing `AnimatedSprite` vs `AnimatedImage` scroll fps was found; the advantage is inferred from documented mechanics (single texture, every-frame caching in AnimatedImage), not measured. `AnimatedSprite` behaviour under delegate reuse (`reuseItems`/pooling) was not documented in sources found.

## Shader-based frame selection (ShaderEffect / QSGMaterial)

### Takeaway
Feasible and Qt-idiomatic for picking a frame by uniform, but it buys nothing over a source-rect change for plain playback; it only pays off if you also want effects (crossfade between frames, tint, masking). Budget for `.qsb` build integration and texture-atlas quirks.

### Cited Findings
- Documented: Qt 6 `ShaderEffect` takes file/qrc URLs to precompiled `.qsb` shaders (Vulkan-style GLSL compiled offline/at build time via `qsb` / `qt_add_shaders()`); inline GLSL strings from Qt 5 are no longer feasible — [ShaderEffect](https://doc.qt.io/qt-6/qml-qtquick-shadereffect.html).
- Documented: a QML property can be mapped to a shader uniform (`QRectF` -> `vec4`, `QPointF`/`QSizeF` -> `vec2`, float/int likewise), so a per-frame rect/offset uniform is supported — [ShaderEffect](https://doc.qt.io/qt-6/qml-qtquick-shadereffect.html).
- Documented atlas behaviour: if a texture allocated in the engine's atlas is passed to `ShaderEffect`, it is by default copied into a standalone texture (more memory) unless you set `supportsAtlasTextures` or declare `uniform vec4 qt_SubRect_<name>`; correct sub-rect sampling is `qt_SubRect_source.xy + qt_SubRect_source.zw * qt_MultiTexCoord0` — [ShaderEffect](https://doc.qt.io/qt-6/qml-qtquick-shadereffect.html).
- Documented: `ShaderEffect` "may not be supported" depending on backend; with the `software` backend effects are not rendered at all — [ShaderEffect](https://doc.qt.io/qt-6/qml-qtquick-shadereffect.html).
- General graphics knowledge (non-Qt sources): mipmapped atlases bleed between frames; standard fixes are padding/gutters between frames, extruding edge pixels into the padding, and/or disabling or limiting mip levels for fixed-size atlas textures — [Bugnet](https://bugnet.io/blog/how-to-fix-texture-bleeding-and-seams-in-an-atlas); [Kyle Halladay, 2016](https://kylehalladay.com/blog/tutorial/2016/11/04/Texture-Atlassing-With-Mips.html); [Unity Discussions](https://discussions.unity.com/t/how-to-deal-with-texture-bleeding-and-mipmaps-in-atlas/633788).

### Inferences
- For fixed 170px cards the bleeding fix is cheap: 2-4px padding with edge extrusion in the Go packer, `ClampToEdge`, and either no mipmaps (`mipmapFiltering = Nearest`/off) or 1:1 texture-to-screen sizing. HiDPI only changes the strip resolution the Go backend should emit (generate at 2x, let sampling downscale).
- A custom `QSGMaterial` on `QSGGeometryNode` avoids QML `ShaderEffect` overheads and atlas copying, but is substantially more code (shader, uniform buffer, render-thread material lifecycle) for the same UV math a `QSGImageNode::setSourceRect` already does — documented scene-graph guidance lists `QSGTextureMaterial`/`QSGOpaqueTextureMaterial` as the convenient textured-geometry materials [Qt 6.12 Scene Graph](https://doc.qt.io/qt-6.12/qtquick-visualcanvas-scenegraph.html).

### Gaps
- No authoritative Qt source on maximum texture size for atlas strips was found (hardware/driver dependent); a very long GIF strip could exceed limits — mitigate by capping frames/duration in the Go generator and/or wrapping to a 2D grid. No Qt-specific source on mipmap bleeding in `QSGImageNode` atlases was found; the bleeding findings above are general OpenGL practice.

## QQuickPaintedItem

### Takeaway
Wrong tool for per-frame GIF playback in a scrolling grid: documented CPU paint into a `QImage` plus texture upload per update on the render thread; Qt's own scene-graph doc says painted items are a two-step operation and direct scene-graph use is "always significantly faster."

### Cited Findings
- Documented (6.12): default `RenderTarget::Image` paints with `QPainter` into a `QImage` using the raster engine, then content "needs to be uploaded to graphics memory afterward, this operation can potentially be slow if the item is large"; `update()` only schedules a repaint on the next rendered frame and only if visible — [QQuickPaintedItem 6.12](https://doc.qt.io/qt-6.12/qquickpainteditem.html).
- Documented: `FramebufferObject` render target enables hardware-accelerated painting only as of Qt 6.9 and only with OpenGL (ignored otherwise / in 6.0-6.8), trading away anti-aliasing quality, and FBO resizing is costly — [QQuickPaintedItem 6.12](https://doc.qt.io/qt-6.12/qquickpainteditem.html).
- Documented: `paint()` runs on the renderer thread with the GUI thread blocked (safe, but creating QObjects/timers/signals there is dangerous); scene-graph doc warns painted items rasterize then draw the surface, two steps — [QQuickPaintedItem 6.12](https://doc.qt.io/qt-6.12/qquickpainteditem.html); [Qt 6.12 Scene Graph](https://doc.qt.io/qt-6.12/qtquick-visualcanvas-scenegraph.html).
- Anecdote (2020): author found `QQuickPaintedItem` uses the software rasterizer and is fine only when "not pumping frames 60 times per second" — exactly the opposite of this use case — [Tobias Marciszko](https://tobiasmarciszko.github.io/custom-drawing-in-qml/).

### Inferences
- With ~20 visible animated cards each repainting per frame, CPU raster + upload scales with visible card count x fps and directly competes with scroll; there is no batching benefit. Reserve `QQuickPaintedItem` for non-animated overlays, if at all.

### Gaps
- None material: documented mechanics are sufficient to reject this approach for animated frames.

## Shared decoded-frame cache in C++

### Takeaway
Use your own small, refcounted, byte-budgeted cache keyed by preview id holding either `QImage` frame sets or (better) the packed strip + delays; `QCache` gives you LRU-by-cost eviction but its raw-pointer ownership makes it unsafe to hand pointers to delegates — wrap entries in `QSharedPointer`. `QPixmapCache` is a poor fit (main-thread-only, 10MB default).

### Cited Findings
- Documented: `QCache<Key,T>` evicts least-recently-used entries when total cost exceeds `maxCost`, owns inserted objects and "may be deleted at any time" (immediately if cost > maxCost); `object()` returns an owned-by-cache pointer; for implicitly shared types `totalCost()` may exceed `maxCost` — [QCache 6.12](https://doc.qt.io/qt-6/qcache.html).
- Documented: all `QCache` functions are reentrant (safe concurrently only with separate data; same-instance concurrent access must be serialized by the caller) — [QCache 6.12](https://doc.qt.io/qt-6/qcache.html); [thread reentrancy rules](https://doc.qt.io/qt-6/threads-modules.html). Secondary sources state plainly `QCache` is not thread-safe for concurrent insert/lookup without external locking — [Runebook QCache](https://runebook.dev/en/docs/qt/qcache/size).
- Documented: `QPixmapCache` is "only usable from the application's main thread," default limit 10240KB, stores `QPixmap` (approx w*h*depth/8 bytes), LRU eviction, internally a `QCache` — [QPixmapCache 6.12](https://doc.qt.io/qt-6/qpixmapcache.html). `QPixmap` is a GUI-thread class per threading basics — [KDAB eight rules](https://www.kdab.com/the-eight-rules-of-multithreaded-qt/).
- Documented decode-off-thread basis: `QImage` implicitly shared/reentrant, safe as a thread-local value, pass between threads via signals/slots — [Thread Support in Qt Modules](https://doc.qt.io/qt-6/threads-modules.html).
- Documented alternative for async image supply: `QQuickImageProvider` with async loading runs `requestImage` in a separate thread (ImageResponse model) — [QQuickImageProvider 6.12](https://doc.qt.io/qt-6/qquickimageprovider.html).

### Inferences
- Design people converge on: `QCache<QString, FrameSet>` (cost = bytes) behind a `QMutex`, entries held as `QSharedPointer<FrameSet>` so delegates keep frames alive after eviction; decode on a small worker pool (`QtConcurrent`/QThreadPool) fed by demand signals from delegates; GUI thread only inserts/handles completion. Byte budget sized as visible-cards x strip size plus headroom (e.g. 32-64MB), not all 200 previews.
- `QPixmapCache` could hold just the static poster per card if posters are needed on the GUI thread, but its 10MB default and pixmap-per-frame cost make it the wrong store for frame sets.
- If Go emits strips, the "cache" degenerates to caching strip bytes/`QImage` + delay table — decode cost moves entirely to Go, C++ cache is mostly memory management.

### Gaps
- No surveyed real project publishes a ready-made refcounted GIF frame cache for QML; the design above is assembled from documented `QCache`/`QImage` semantics, not copied from a codebase. Whether `QCache` eviction under concurrent delegate access has known Qt 6.12 pitfalls beyond the documented ownership warning was not verified.

## Offscreen / visibility policy and concurrent-animation limits

### Takeaway
Qt gives you the hooks (view pooling signals, `visible` does not track on-screen position, `cacheBuffer` delegates are instantiated but not painted) but no built-in "pause offscreen animations" — pause policy must be explicit in the delegate/item: pause on pool/resize-off, and cap how many visible cards animate simultaneously.

### Cited Findings
- Documented: `ListView` only loads delegates needed to fill the view; `cacheBuffer` retains extra delegates outside the visible area but they are "not painted"; with `reuseItems`, pooled delegates emit `pooled`/`reused`, and the doc advises: "If an item has timers or animations, consider pausing them on receiving the `pooled` signal... to avoid using CPU resources for items that are not visible" (example pauses/resumes a `RotationAnimation` on pooled/reused) — [ListView 6.12](https://doc.qt.io/qt-6/qml-qtquick-listview.html).
- Documented: `Item.visible` "does not change... if this item moves off-screen" — visible != on-screen, so visibility alone cannot gate playback — [Item QML Type](https://doc.qt.io/qt-6/qml-qtquick-item.html).
- Documented: `AnimatedImage.playing` defaults to `true` (starts immediately) and `paused` is separate state the app must drive — [AnimatedImage 6.12](https://doc.qt.io/qt-6/qml-qtquick-animatedimage.html). `AnimatedSprite` likewise has `running` default true and `paused` manual control — [AnimatedSprite](https://doc.qt.io/qt-6/qml-qtquick-animatedsprite.html).
- Documented clock options: `FrameAnimation` with `frameTime` accumulation for real-dt advancement, and per-frame skipping pattern (`currentFrame % 2`) is shown in Qt's own docs for staggering heavy elements — [FrameAnimation](https://doc.qt.io/qt-6/qml-qtquick-frameanimation.html).

### Inferences
- Practical policy for this grid: (1) play only when delegate is in view (geometry intersection with the viewport, computed by the view/model or a `GridView.onPooled/onReused`-equivalent — note GridView pooling signals were not verified in sources found, ListView's are documented above); (2) global budget in the C++ manager: at most N playing (N ~ visible count, tunable), priority to hover/viewport-centre, others show poster/first frame; (3) performance mode sets the budget to 0 (static posters) — required fallback; (4) pause advancing while the window is hidden/scrolling fast (flick velocity) to keep the scroll path free, resume on settle. These are design inferences; no surveyed codebase publishes this exact policy.
- With a source-rect atlas item, "paused" costs nothing (no timer running, no node dirty) — the cheapest pause state of all approaches compared.

### Gaps
- `GridView` pooling/reuse signal availability in Qt 6.12 was not verified (only ListView documented above); on-screen intersection helpers for delegates were not found in sources. No sourced example of a concurrent-animation cap in a real Qt app was found — the budget pattern is inference.

## Effort estimate per approach (small team, already on Qt 6.12 C++/QML + Go)

### Takeaway
Cheapest robust path: Go emits grid strips + timing JSON, C++ item is a thin `QQuickItem` over `QSGImageNode` advanced by `FrameAnimation` (or even pure-QML `AnimatedSprite` first). Per-frame-texture custom items and shaders cost more for no playback gain; `QQuickPaintedItem` should be rejected outright.

### Cited Findings
- `AnimatedSprite` (pure QML, no C++) exists and is documented with uniform duration/rate and interpolate-off option — [AnimatedSprite](https://doc.qt.io/qt-6/qml-qtquick-animatedsprite.html).
- Custom `QQuickItem` + `updatePaintNode` requires `ItemHasContents`, node reuse, ownership flags, `markDirty` discipline — [Custom Geometry example](https://doc.qt.io/qt-6/qtquick-scenegraph-customgeometry-example.html).
- `QSGImageNode` sub-rect API is the documented primitive for atlas playback — [QSGImageNode 6.12](https://doc.qt.io/qt-6.12/qsgimagenode.html).
- Qt 6 shaders require `.qsb` build-time compilation (`qsb`/`qt_add_shaders`) — [ShaderEffect](https://doc.qt.io/qt-6/qml-qtquick-shadereffect.html).
- `QQuickPaintedItem` CPU-paint + upload per update is documented — [QQuickPaintedItem 6.12](https://doc.qt.io/qt-6.12/qquickpainteditem.html).

### Inferences
- Estimates are relative engineering judgment for a team already shipping this stack; Go-side strip packing (grid layout, delay quantization, padding/extrusion, poster extraction, timing sidecar) is common to atlas and shader options and is the bulk of the work in both.
- `AnimatedSprite` + Go strips: ~2-4 days including Go packer, delegate wiring, pause-on-pool, poster/perf-mode fallback. Limitation: uniform frame duration/size only.
- Custom `QQuickItem` + `QSGImageNode` + shared cache: ~1-2 weeks. Adds variable delays/rects, byte-budget cache, decode workers if Go strips are not used, concurrency budget, lifecycle testing (texture ownership, recycle, HiDPI).
- ShaderEffect atlas selection: ~1-2 weeks on top of the same Go artifacts (qsb pipeline, sub-rect uniforms, bleeding tests); justified only if frame blending/effects are wanted.
- Per-frame-texture custom item (pre-decoded frames, texture per frame): ~1 week, but retains per-frame upload cost when frames cycle — strictly worse than atlas for this case unless frames already exist as textures for another reason.
- `QQuickPaintedItem`: ~2-3 days to build, not recommended at any saving (documented CPU cost, FBO path OpenGL-only since 6.9).

### Gaps
- Estimates are unverified against this codebase (grid implementation details — GridView vs custom Flickable/PathView, existing Go generator shape — not inspected in this research). No sourced benchmark exists for any option; recommend a one-card prototype measuring scroll fps with `qt.scenegraph.time.*` logging categories, which Qt documents for texture-upload and render-loop timing — [Qt 6.12 Scene Graph](https://doc.qt.io/qt-6.12/qtquick-visualcanvas-scenegraph.html).
