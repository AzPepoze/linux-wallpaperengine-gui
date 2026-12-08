# Alternative media formats/pipelines for animated wallpaper-preview thumbnails (Qt 6.12 QML, Linux/Wayland)

Scope: ~200-card virtualized grid, ~170px looping muted previews, dozens visible at once, Go backend may transcode. Checked December 2026 against Qt 6.12.1 online docs unless a different version is stated on the line. No audio, seamless loop required.

## QtMultimedia: MediaPlayer + VideoOutput/VideoSink with transcoded WebM/MP4

### Takeaway
Viable and the only option with a real codec pipeline (inter-frame compression, hardware decode path), but Qt 6.12's default desktop backend is FFmpeg, not GStreamer; VA-API texture conversion is off by default, per-instance overhead at dozens of players is undocumented, and no established open-source QML grid-of-videos pattern was found.

### Cited Findings
- In Qt 6.12 the main backend is built on FFmpeg and "is the default on all platforms except WebAssembly and embedded Linux/Boot2Qt"; GStreamer is default only for Boot2Qt/embedded and is "only recommended for embedded applications" — [Qt Multimedia 6.12.1 index](https://doc.qt.io/qt-6/qtmultimedia-index.html)
- FFmpeg backend ships with FFmpeg 9.0.2 in the 6.12.1 online installer; on Linux/X11 deployment tools do **not** auto-deploy FFmpeg, so apps must bundle it or depend on the OS copy — [Qt Multimedia 6.12.1 index](https://doc.qt.io/qt-6/qtmultimedia-index.html)
- Hardware decode backends selectable in the FFmpeg plugin include `vaapi`, `cuda`, `qsv`, `drm`, `vdpau`, `vulkan`, `opencl`; availability depends on OS, drivers, FFmpeg version/config, and some (drm/opencl/qsv/vdpau/vulkan) are untested by Qt maintainers — [Advanced FFmpeg Configuration, Qt 6.12](https://doc.qt.io/qt-6/advanced-ffmpeg-configuration.html)
- VA-API hardware texture conversion is **disabled by default**; enable it with `QT_XCB_GL_INTEGRATION=xcb_egl` (an XCB-named knob to verify under native Wayland), or disable conversions entirely with `QT_DISABLE_HW_TEXTURES_CONVERSION=1` — [Advanced FFmpeg Configuration, Qt 6.12](https://doc.qt.io/qt-6/advanced-ffmpeg-configuration.html)
- Qt's Linux notes list the driver packages that matter for HW decode: `intel-media-va-driver` (Gen 8+/Arc), `i965-va-driver` (older Intel), `mesa-va-drivers` (AMD), `nvidia-driver` (525+) — [Qt Multimedia on Linux, 6.12](https://doc.qt.io/qt-6/qtmultimedia-linux.html)
- The GStreamer backend (embedded default) supports DMA-BUF/GLMemory zero-copy frames when the pipeline elements produce supported formats, and warns that software conversion "can result in dropped frames and unresponsiveness due to heavy CPU load" — [Qt Multimedia GStreamer backend, 6.12](https://doc.qt.io/qt-6/qtmultimedia-gstreamer.html)
- GStreamer backend known issues explicitly include: "Seeking, playback rates, loop, switching sinks have known bugs" — [Qt Multimedia GStreamer backend, 6.12](https://doc.qt.io/qt-6/qtmultimedia-gstreamer.html)
- Backend is switchable at runtime with `QT_MEDIA_BACKEND=ffmpeg|gstreamer|...`; distro builds ship backends as separate packages (Arch: `qt6-multimedia-ffmpeg` vs `qt6-multimedia-gstreamer`, both provide `qt6-multimedia-backend`) — [changing backends](https://doc.qt.io/qt-6/qtmultimedia-index.html#changing-backends); [Arch qt6-multimedia-ffmpeg vs gstreamer discussion](https://bbs.archlinux.org/viewtopic.php?id=290369)
- QML API surface needed here exists: `MediaPlayer.loops` (set `MediaPlayer.Infinite`), `pause()`/`play()`/`stop()`, `position` settable when `seekable`, `mediaStatus` goes LoadingMedia→LoadedMedia→BufferedMedia — [MediaPlayer QML, 6.12](https://doc.qt.io/qt-6/qml-qtmultimedia-mediaplayer.html)
- `VideoOutput` renders into the Qt Quick scene via its underlying `QVideoSink`; new in 6.9 are `endOfStreamPolicy` (ClearOutput default / KeepLastFrame) and `clearOutput()` — [VideoOutput QML, 6.12](https://doc.qt.io/qt-6/qml-qtmultimedia-videooutput.html)
- Qt forwards H.264 patent/royalty exposure to the implementer regardless of backend — [Qt Multimedia 6.12.1 index](https://doc.qt.io/qt-6/qtmultimedia-index.html#licenses-and-attributions)
- No Wayland-specific VideoOutput limitation is documented: the Linux page's Wayland section covers only screen capture (xdg-desktop-portal + PipeWire 0.3), implying VideoOutput is an ordinary in-scene item, not a separate `wl_surface` per thumbnail — [Qt Multimedia on Linux, 6.12](https://doc.qt.io/qt-6/qtmultimedia-linux.html)

### Inferences
- Muted looping is trivially satisfiable: transcode without an audio track and attach no `AudioOutput`; `loops: MediaPlayer.Infinite` covers looping on the FFmpeg backend. (API facts cited above; combination is inference.)
- Per-instance cost at 170px is dominated by fixed overhead (demuxer context, decoder instance, thread(s), buffers), not pixels: a 170×96 frame is ~16k pixels vs 2.07M for 1080p. Thirty simultaneous players is therefore a "30 decoder instances" problem first and a "pixels" problem second.
- With VAAPI texture conversion off by default, the FFmpeg path likely copies decoded frames to system memory and re-uploads as textures per frame on Linux — cheap bytes at 170px, but a sync/copy per frame per card.
- Thumbnail transcode target should be MP4/H.264 ( widest HW-decode support per the driver list above) with short/no B-frames and frequent keyframes so `position` seeks and loop restarts land quickly; WebM/VP9 saves bytes but HW decode coverage varies by GPU generation (no Qt-specific benchmark found — see Gaps).
- Scroll behavior must be self-managed: reuse a small pool of players, show a static poster frame first, `pause()` off-screen/settling delegates, `play()` only when the grid is idle. Nothing in QtMultimedia does this pooling for you.
- First-frame latency has no published number; the player must probe/open the file and reach BufferedMedia before frames render, so expect a poster-frame-until-ready UX.

### Gaps
- No published per-instance CPU/memory figures for QtMultimedia FFmpeg/GStreamer at thumbnail size, and no latency-to-first-frame measurements — needs a local spike (e.g. 30× 170×96 H.264 loops, `QT_FFMPEG_DEBUG=1` codec dump per [Advanced FFmpeg Configuration](https://doc.qt.io/qt-6/advanced-ffmpeg-configuration.html)).
- No real Qt/QML app found that runs dozens of simultaneous `VideoOutput` thumbnails in a scrolling grid (see Comparable apps section); performance claims cannot be borrowed from prior art.
- Whether `QT_XCB_GL_INTEGRATION=xcb_egl` enables VAAPI HW textures under **native Wayland** (vs XWayland) in 6.12 is not stated in the docs fetched.

## Animated WebP and APNG in Qt (qtimageformats / QMovie)

### Takeaway
Animated WebP is first-class: shipped in qtimageformats 6.12, playable via AnimatedImage/QMovie with proper loop/delay handling in the handler — but it goes through the same QMovie timing loop that makes GIF janky, so format switch alone does not fix scroll jank. APNG has no upstream plugin; only third-party plugins exist.

### Cited Findings
- QtGui built-in formats include GIF/PNG/JPEG; qtimageformats adds optional plugins, including `WEBP` read/write with bundled libwebp, and `MNG` read-only with codec **not bundled** — [Qt Image Formats, 6.12.1](https://doc.qt.io/qt-6/qtimageformats-index.html)
- Qt 6.12.1 bundles **libwebp 1.6.0** for the qwebp plugin when no system libwebp is found — [libwebp attribution, 6.12.1](https://doc.qt.io/qt-6/qtimageformats-attribution-libwebp.html)
- `AnimatedImage` plays "animations stored as images containing a series of frames, such as those stored in GIF files" and defers to `QMovie::supportedFormats()` for the format list — [AnimatedImage QML, 6.12.1](https://doc.qt.io/qt-6/qml-qtquick-animatedimage.html)
- The qwebp handler demuxes animated WebP (`WebPDemuxGetI` frame/loop counts), composites frames with blend/disposal methods, and reports `loopCount()`/`nextImageDelay()` to QImageReader — [qwebphandler.cpp, qtimageformats](https://codebrowser.dev/qt6/qtimageformats/src/plugins/imageformats/webp/qwebphandler.cpp.html); handler overview (secondary) — [DeepWiki: WebP Format Support](https://deepwiki.com/qt/qtimageformats/4.2-webp-format-support)
- QMovie cache modes: `CacheNone` (default, re-decodes) vs `CacheAll` (keeps every frame in memory for the object's lifetime); caching also enables looping from sequential devices — [QMovie, 6.12.1](https://doc.qt.io/qt-6/qmovie.html#cacheMode-prop)
- AnimatedImage warns: "When animated images are cached, every frame of the animation will be cached"; `sourceSize` bounds cached-frame pixels — [AnimatedImage QML, 6.12.1](https://doc.qt.io/qt-6/qml-qtquick-animatedimage.html); `sourceSize` on Image "sets the maximum number of pixels stored for cached frames" — [Image QML, 6.12.1](https://doc.qt.io/qt-6/qml-qtquick-image.html#sourceSize-prop)
- APNG is absent from the upstream qtimageformats plugin table (no APNG row; MNG is the only other multi-frame entry) — [Qt Image Formats, 6.12.1](https://doc.qt.io/qt-6/qtimageformats-index.html)
- Third-party APNG plugins exist: jurplel/QtApng (BSD-3, last push/release 1.3.0 on 2025-02-28, fork of Skycoder42/QtApng) — [github.com/jurplel/QtApng](https://github.com/jurplel/QtApng); mistificator/qapng notes `.png` files are claimed by the PNG plugin so APNG needs a `.apng` rename or explicit `QMovie movie("path.png", "apng")` — [github.com/mistificator/qapng](https://github.com/mistificator/qapng)
- Independent analysis of QMovie's `_q_loadNextFrame` timing concludes playback of GIF **and** WebP systematically runs slower than declared frame delays because the next-frame timer starts only after the previous frame's load + slot overhead; bug QTBUG-133747 (filed against 6.8.2, still open per Dec 2026 forum thread) — [Stack Overflow: QMovie stuttering with animated WebP (PyQt/PySide 6.7–6.9)](https://stackoverflow.com/questions/79672044/qmovie-is-stuttering-lagging-when-using-an-animated-webp-file-on-both-pyqt6-a); [Qt Forum thread on QTBUG-133747](https://forum.qt.io/topic/162910/could-you-maybe-vote-on-this-issue-so-that-the-devs-could-see-and-investigate-stuttering-with-qmovie-and-the-animatedimage-qml-type)
- Distro packaging (WebP is a **separate** package from qtbase everywhere): Arch `qt6-imageformats` ("Plugins for additional image formats: TIFF, MNG, TGA, WBMP", depends libwebp) — [Arch qt6-imageformats 6.12.1](https://archlinux.org/packages/extra/x86_64/qt6-imageformats/); Debian `qt6-image-formats-plugins` depends on `libwebp7`, `libwebpdemux2`, `libwebpmux3` — [Debian qt6-image-formats-plugins](https://packages.debian.org/sid/qt6-image-formats-plugins); Fedora `qt6-qtimageformats` depends on libwebp — [Fedora qt6-qtimageformats 6.11.2-1.fc45](https://packages.fedoraproject.org/pkgs/qt6-qtimageformats/qt6-qtimageformats/fedora-45.html)

### Inferences
- Animated WebP via AnimatedImage will decode smaller files than GIF at equal visual quality (lossy VP8 intra frames + disposal-optimized sub-rects vs 256-color palette GIF), easing scroll-in IO; but steady-state per-frame cost is still QMovie→QImageReader decode+composite per frame unless `cache:true`, and the QTBUG-133747 timing flaw applies unchanged.
- At 170px with `sourceSize` set and `cache:true`, animated WebP is functionally a sprite strip with a worse timedecoder and better compression; the win vs GIF is file size/IO, not smoothness.
- Shipping APNG means vendoring+building a third-party plugin per distro/arch and handling the `.png`-claimed-by-PNG-plugin detection problem — a packaging burden no major distro absorbs for you.
- MNG is upstream but read-only with an unbundled codec — not a practical transcode target.

### Gaps
- No Qt-specific decode-cost benchmark (GIF vs animated WebP frames/sec at 170px) found; the "30–50% smaller" folklore rests on secondary/forum sources (e.g. [DOOM9 APNG vs Animated WebP thread](https://forum.doom9.org/showthread.php?t=185793), which also notes a real video codec with P-frames beats both) — treat size claims as directional.
- Whether QTBUG-133747 is fixed in 6.12 could not be confirmed from Qt bug tracker in this session (tracker inaccessible); the Stack Overflow report covers ≤6.9.1 and the forum thread (2025) treats it as open.

## Lottie (QtLottie / rlottie)

### Takeaway
Not applicable to arbitrary GIF previews: Lottie is a JSON **vector** animation format, and GIF→Lottie conversion either embeds raster frames (no benefit, likely larger) or traces shapes (lossy, only works for flat artwork). Qt's own module exists in the 6.12 line but its open-source licensing for non-LTS 6.12 needs verification.

### Cited Findings
- Lottie files are "json-based file format for describing 2d vector graphics animations… created/exported directly from After Effects by a plugin called Bodymovin" — [qt/qtlottie.git](https://code.qt.io/cgit/qt/qtlottie.git)
- KDE's mirror of Qt's qtlottie carries a `v6.12.0` tag (2026-09-26) plus 6.12.0-rc1/betas, so the module is present in the 6.12 line — [Qt Project/qtlottie tags, invent.kde.org](https://invent.kde.org/qt/qt/qtlottie/-/tags)
- LTS branches carry `-lgpl` tags (e.g. `v6.8.5-lts-lgpl` 2026-10-08, `v6.5.10-lts-lgpl` 2026-08-26), implying LGPL terms at least on LTS open-source releases — [Qt Project/qtlottie tags](https://invent.kde.org/qt/qt/qtlottie/-/tags)
- A Yocto recipe for qtlottie 6.5.10 lists license "The-Qt-Company-Commercial (GPL-3.0-only & Qt-GPL-exception-1.0)" — [layers.openembedded.org qtlottie 6.5.10](https://layers.openembedded.org/layerindex/recipe/380783/)
- Samsung rlottie describes itself as rendering "vector based animations and art in realtime" — [github.com/Samsung/rlottie](https://github.com/Samsung/rlottie)
- GIF→Lottie converters embed raster: GIF Master states outputs "preserve the same raster frames… They do not turn bitmap artwork into editable vector" shapes — [gif-master.com GIF to Lottie](https://gif-master.com/en/tools/gif-to-lottie); Hupng: "produces a raster Lottie. A GIF has no shapes to describe, only pixels" — [hupng.com GIF to Lottie](https://hupng.com/gif-to-lottie); LottieFyr offers raster embedding **or** Potrace tracing "suitable artwork" into vector shapes — [lottiefyr.com](https://lottiefyr.com/)
- EasyLottie editorial: "GIF-to-Lottie conversion remains raster and may be larger than the GIF" — [easylottie.com blog: Lottie vs GIF](https://www.easylottie.com/en/blog/lottie-vs-gif)

### Inferences
- A raster-embedded Lottie is strictly worse than a sprite strip for this use case: base64-inflated JSON wrapping PNG/JPEG frames, decoded by a vector renderer plus raster blit, for zero compression or smoothness gain.
- True vector tracing of photographic/scene GIFs is not viable: Potrace-style tracing assumes flat color regions, so wallpaper scenes would posterize badly and explode node counts.
- Even where QtLottie licensing works out, per-frame cost ≥ sprite strip (scene graph evaluation + raster draw vs texture offset).

### Gaps
- Exact license terms of qtlottie **6.12.0 non-LTS** (commercial-only vs LGPL) not verified from a primary license page in this session; a guessed docs URL 404'd and the Yocto recipe reflects 6.5.10. Verify before any reliance.
- No benchmark of QtLottie raster-frame playback cost found.

## Pre-rendered frame sequences (separate JPEG/PNGs, or one strip/atlas)

### Takeaway
The most predictable option: decode happens once (Go backend pre-renders), per-frame advance is a texture offset or a cached-texture swap with **no codec and no QMovie timer**. Costs move to memory (all frames resident) and asset management (many files or one big texture).

### Cited Findings
- `SpriteSequence`+`Sprite` animate frames from a single image file: frames form a contiguous sequence wrapping rows; `Sprite` exposes `frameCount`, `frameWidth/Height`, `frameX/Y`, `frameRate`/`frameDuration`, `randomStart`; if frame size is omitted, square frames in one long row are assumed — [Sprite QML, 6.12](https://doc.qt.io/qt-6/qml-qtquick-sprite.html); `SpriteSequence` supports `running` pause and `jumpTo()` — [SpriteSequence QML, 6.12](https://doc.qt.io/qt-6/qml-qtquick-spritesequence.html)
- For plain `Image`: locally available images load **synchronously by default** (UI blocks) unless `asynchronous:true` (separate thread); images are cached and shared — identical `source` = one loaded copy; `sourceSize` bounds stored pixels; **changing `sourceSize`/`sourceClipRect` dynamically reloads the source** — [Image QML, 6.12.1](https://doc.qt.io/qt-6/qml-qtquick-image.html#performance); [sourceClipRect note](https://doc.qt.io/qt-6/qml-qtquick-image.html#sourceClipRect-prop)
- `AnimatedImage` is **not compatible with QQuickImageProvider**, so a Go-fed in-memory frame provider cannot drive AnimatedImage directly — [AnimatedImage QML, 6.12.1](https://doc.qt.io/qt-6/qml-qtquick-animatedimage.html#source-prop)
- Image supports compressed texture containers (PKM/KTX/ASTC) when the graphics driver/runtime supports them; desktop recommendation given is DXTn/BCn formats — [Image: Compressed Texture Files, 6.12.1](https://doc.qt.io/qt-6/qml-qtquick-image.html#compressed-texture-files)

### Inferences
- **Single strip/atlas + SpriteSequence**: one decode at scroll-in, then per-frame cost ≈ shader UV offset (effectively free vs decode). GPU memory = full strip (frames × frame bytes), same as AnimatedImage `cache:true`, but with no per-frame CPU work. Seek = set frame index, O(1).
- **Separate files + source swaps**: first loop populates Qt's image cache (all frames resident, same memory as strip), subsequent swaps are cache hits; but initial fill is N file opens/decodes through the async loader, and 200 cards × ~100 frames = ~20k small files is a filesystem/sync burden the Go backend must manage.
- Strip geometry must respect max texture size: a 170×96×120-frame vertical strip is 170×11520 — over the common 8192 limit — so tile into a grid atlas (e.g. 8 columns) rather than one column. (Texture-limit arithmetic is inference from standard GL/Vulkan limits; Qt may downscale/reject oversized textures.)
- KTX/BCn compressed textures could cut strip GPU memory ~4–6× vs RGBA (inference from the docs' desktop DXn recommendation), at the cost of driver-support variance.
- Variable frame delays (present in source GIFs) need either resampling to constant fps at transcode time (Go side) or a custom item driving the strip by elapsed-time lookup — SpriteSequence only offers fixed rate/duration per Sprite.

### Gaps
- No published SpriteSequence perf numbers at dozens-of-instances scale; the "free frame advance" claim is architectural inference from the single-texture design, not measured.
- Whether SpriteSequence handles NPOT/atlas tiling exactly as needed for wrapped rows at 170px with HiDPI scaling was not verified against a running example.

## Comparable open-source apps: what they actually do for animated previews in grids

### Takeaway
Nobody in the Linux open-source ecosystem ships dozens of simultaneously-decoding animated thumbnails in a grid: file managers extract one static frame, players pre-generate static thumbnails, wallpaper tools decode **one** full-screen surface. Steam is the closest large-scale precedent and it server-transcodes to sized assets.

### Cited Findings
- KDE Dolphin video thumbnails come from thumbnailer plugins (ffmpegthumbnailer/kffmpegthumbnailer) that "just extract random frame from the video" — a single static image — [Ask Ubuntu: KDE Dolphin video thumbnailer](https://askubuntu.com/questions/679569/is-there-a-kde-dolphin-thumbnail-creator-for-video-files-that-would-use-built-in); ffmpegthumbs generating static thumbnails is treated as normal behavior in KDE's own forum — [discuss.kde.org](https://discuss.kde.org/t/dolphin-has-what-looks-like-tv-static-for-some-of-my-video-files/51062)
- mpv's thumbnail script pre-generates static thumbnails (default max 200×200, cached on disk under `/tmp/mpv_thumbs_cache`) shown on seekbar hover, generated by ffmpeg or mpv sub-invocations in advance — [github.com/TheAMM/mpv_thumbnail_script](https://github.com/theamm/mpv_thumbnail_script); thumbfast does on-the-fly **static** frame grabs for the same hover-preview purpose — [github.com/po5/thumbfast](https://github.com/po5/thumbfast)
- Steamworks accepts PNG/JPG/GIF/WEBP/MP4/WEBM for page assets, **automatically transcodes server-side**, caps animated assets at 12s, and recommends BT.709 color space on export — [Steamworks: Store Page Extra Asset Management](https://partner.steamgames.com/doc/store/page/assets)
- KDE-centric wallpaper tools decode video for the single desktop surface, not grids: ZWall advertises "mp4, mkv, webm, mov and gif; hardware-decoded, looping" video wallpapers — [github.com/TheHolyOneZ/ZWall](https://github.com/TheHolyOneZ/ZWall); skwd-wall renders pickers/scenes via Vulkan and notes video wallpapers on KDE require the separate Smart Video Wallpaper Reborn Plasma plugin — [github.com/liixini/skwd-wall README](https://github.com/liixini/skwd-wall/blob/main/README.md)
- Kwal (KDE Plasma utility) claims a thumbnail grid "including images and videos with inline previews" — implementation not inspected — [github.com/iguruspain/kwal](https://github.com/iguruspain/kwal)
- Matuwall (Wayland picker) advertises a "fast raw thumbnail cache" — i.e. pre-rendered static thumbs, no live decode claim — [github.com/naurissteins/Matuwall](https://github.com/naurissteins/Matuwall)
- Plasma's own image-wallpaper package is a static-image QML item (`wallpapers/image/imagepackage/contents/ui/main.qml`) — [KDE/plasma-workspace on GitHub](https://github.com/KDE/plasma-workspace/blob/master/wallpapers/image/imagepackage/contents/ui/main.qml)

### Inferences
- The ecosystem pattern is uniform: **pre-render (static or short loop) at transcode time, decode at most one animated surface live**. Grids everywhere else show static frames extracted once.
- Steam validates the "backend transcodes to a bounded asset" approach but only for page-hero assets (≤12s), not dozens of simultaneous loops.
- Kwal's "inline video previews" claim is the one apparent counter-example; if real, it's the best prior art to read before committing to MediaPlayer-in-grid.

### Gaps
- KDE Plasma Settings wallpaper **picker delegate** code was not verified in this session (invent.kde.org pages returned only a loading shell); the static-image conclusion for the picker rests on the image-package QML + absence of any animated-preview documentation found.
- Kwal's inline-preview implementation (MediaPlayer? mpv? pre-rendered loops?) not inspected.
- No Steam client (library grid) implementation details found; only the server-transcode policy is documented.

## Cost model at 170px, dozens visible, 12–60fps

### Takeaway
Pixel math is friendly (170×96 ≈ 16k px/frame); the differentiators are per-instance fixed overhead (video), per-frame CPU decode (AnimatedImage/WebP), and resident memory (any cached-frames scheme). All numbers below are arithmetic from cited frame/memory semantics, **not measurements**.

### Cited Findings
- AnimatedImage caching stores **every frame**; `sourceSize` caps cached pixels per frame — [AnimatedImage QML, 6.12.1](https://doc.qt.io/qt-6/qml-qtquick-animatedimage.html)
- QMovie `CacheAll` keeps all frames in memory for the object's lifetime; `CacheNone` re-decodes each loop — [QMovie, 6.12.1](https://doc.qt.io/qt-6/qmovie.html#cacheMode-prop)
- Image loading is synchronous-by-default/async-on-request, cached and shared per source — [Image QML, 6.12.1](https://doc.qt.io/qt-6/qml-qtquick-image.html#performance)
- SpriteSequence advances frames within one decoded image (no per-frame decode described) — [Sprite QML, 6.12](https://doc.qt.io/qt-6/qml-qtquick-sprite.html)
- MediaPlayer/VideoOutput impose a full demux+decode pipeline per instance; VAAPI HW texture conversion is off by default in 6.12 — [Advanced FFmpeg Configuration](https://doc.qt.io/qt-6/advanced-ffmpeg-configuration.html)

### Inferences
Assumptions: preview 170×96 (16:9 crop) = 16,320 px; RGBA8888 frame = 65,280 B ≈ 64 KiB; YUV420 frame ≈ 24 KiB; 30 visible cards.

| Option | Per-visible-card CPU/frame | Memory/card (100 frames) | 30 cards @24fps | Notes |
|---|---|---|---|---|
| AnimatedImage GIF/WebP, cache on, sourceSize=170 | full decode+composite of 16k px each frame | 100 × 64 KiB ≈ 6.4 MiB (+CPU copy) | 720 decodes/s | drops to ~116 MiB speed-wise if cache off (re-decode every loop); jank per QTBUG-133747 |
| AnimatedImage **without** sourceSize on a 640×360 GIF | decode 230k px/frame (14× pixels) | 100 × 0.9 MiB ≈ 92 MiB | 720 heavy decodes/s | the current jank suspect; sourceSize is mandatory |
| Sprite strip/atlas (JPEG/PNG, decoded once) | ~0 (UV offset) | ≈ 6.4 MiB fragmented as one texture | 720 texture-offset updates/s | best steady-state CPU; memory same as cached AnimatedImage; tile atlas for max-texture limits |
| Separate frame files + Image swaps | cache-hit swap after first loop; JPEG decode on first loop only | ≈ 6.4 MiB once cached | churn only during first loop/scroll-in | ~20k tiny files for 200 cards; async loader queue is the bottleneck |
| MediaPlayer MP4/WebM per card | codec decode of 16k px (HW or SW) + demux; VAAPI copy-up if HW textures off | decoder/buffer pools per instance (unpublished); frames YUV ≈24 KiB in flight | 720 decodes/s across 30 decoder instances | fixed per-instance overhead dominates; pause-offscreen pooling required |
| Lottie (raster-embedded) | raster decode + vector-renderer pass ≥ strip | ≥ strip (+JSON/base64 inflation on disk) | worst of both | no upside for GIF sources |

- At 60fps multiply frame rates by 2.5 (1,800 decodes/s for 30 cards); sprite-strip remains ~free, which is why it wins the model.
- Scroll-in cost ordering (inference): strip = 1 big decode/card ≪ video = format-probe + decoder-open + first-frame latency per card; AnimatedImage cache-on = decode-all-frames before smooth play.
- Disk/IO: animated WebP < MP4 (P-frames, per DOOM9 thread) < GIF typically; strip JPEG/PNG is largest on disk but decoded once. All directional, none measured in Qt.

### Gaps
- Every number above is pixel arithmetic, not a benchmark. Missing measurements (local spike required): (a) 30× MediaPlayer 170×96 H.264 loops — CPU%, RAM/instance, time-to-first-frame, VAAPI on/off; (b) AnimatedImage WebP vs GIF frame-decode ms at 170px with sourceSize set; (c) SpriteSequence scroll FPS with 30 strips resident; (d) whether QTBUG-133747 affects 6.12.
- GPU memory duplication (CPU QImage + GPU texture) assumed ~2× for cached schemes; exact Qt Quick RHI retention not verified.
- HiDPI (300% scaling → 510px effective) multiplies all pixel/memory figures by ~9× if sourceSize isn't scaled accordingly — untested.
