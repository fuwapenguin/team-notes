---
name: flutter-performance
description: Find and fix Flutter jank, memory growth and slow startup - profile mode on a real device, DevTools frame chart (UI vs raster thread), rebuild tracing, memory snapshots, then the fixes (rebuild scope, const, RepaintBoundary, saveLayer/opacity/clip cost, image decode size, lazy lists, isolates) and Impeller notes. Use when a screen stutters, scrolling drops frames, memory climbs, startup is slow, or before claiming a performance fix.
metadata:
  verified: "2026-10-10"
  review-every: "90d"
  sources: "https://docs.flutter.dev/perf/ui-performance https://docs.flutter.dev/perf/best-practices https://docs.flutter.dev/tools/devtools/performance https://docs.flutter.dev/tools/devtools/memory https://docs.flutter.dev/perf/impeller https://docs.flutter.dev/perf/isolates https://docs.flutter.dev/perf/app-size https://api.flutter.dev/flutter/widgets/RepaintBoundary-class.html https://api.flutter.dev/flutter/widgets/Image/Image.network.html"
---

# Flutter performance

Measure first, change one thing, measure again. A fix without a before/after number from the
same device and build mode is a guess.

## Measure in the right mode

- **Profile mode on a physical device.** Debug mode runs asserts and JIT compilation, which cause
  their own jank, so debug numbers mislead. Emulators and simulators have different hardware:
  some operations are faster there, some slower. Test on the slowest device users reasonably
  have. `flutter run --profile` (add `--flavor` as the project needs).
- **Budget:** about 16 ms per frame at 60 Hz (aim for roughly 8 ms build plus 8 ms raster); on
  120 Hz devices the whole frame must fit in about 8 ms.
- Flutter web: timeline events show in Chrome DevTools, not in the Flutter Performance view.

## Read the frame chart (DevTools Performance view)

Each frame is a pair of bars:

| Bar | What runs there | Slow means |
|---|---|---|
| **UI** | Dart: your code and the framework's build / layout / paint, producing the layer tree | Dart work is too expensive: big `build()`, wide rebuilds, sync parsing |
| **Raster** | Turns the layer tree into GPU commands (Skia or Impeller) | The scene is expensive to draw: `saveLayer`, overlapping opacity, clips, shadows. Still caused by the Dart code that built it |

- Red frames are over budget; dark red frames compiled a shader on first use.
- Both red: fix the UI thread first.
- Select a janky frame: **Frame analysis** gives hints, **Timeline events** shows the trace. Add
  your own spans with `Timeline` / `TimelineTask` from `dart:developer`.
- **Enhance tracing**: **Track widget builds**, **Track layouts**, **Track paints**. They cost
  frame time, so use them to find the culprit, not to measure. Track layouts also shows intrinsic
  passes (`<RuntimeType> intrinsics`).
- **More debugging options**: turn off **Render clip layers**, **Render opacity layers** or
  **Render physical shape layers**, repeat the interaction and compare raster time. If it drops,
  that effect is the cost.
- The performance overlay (button in the Performance view, or `P` in the `flutter run` console)
  shows the last 300 frames of both threads on the device.
- Export the trace for the report (DevTools only imports its own exports).

## Fixes for UI-thread jank

1. **Shrink the rebuild.** Call `setState` (or watch a provider) as low in the tree as the change
   reaches. Split large `build()` methods into widgets by how they change. Prefer a
   `StatelessWidget` over a helper function that returns widgets.
2. **`const` constructors** wherever possible: an identical widget instance stops the rebuild walk.
   Keep the `flutter_lints` const lints on.
3. **Pass unchanging subtrees as `child`** to `AnimatedBuilder` / `ValueListenableBuilder` /
   transitions instead of building them inside the builder.
4. **Nothing expensive in `build()`**: no parsing, sorting, formatting of large lists, I/O or
   object graphs. Compute once in state or a provider.
5. **No `operator ==` overrides on widgets** (O(N^2) comparisons); cache widget instances instead.
6. **Avoid intrinsic layout** in lists and grids: give cells a fixed size instead of
   `IntrinsicHeight` / `IntrinsicWidth` over many children.
7. **Move heavy work off the UI isolate** (below).
8. **Strings in loops:** `StringBuffer`, not `+`.

## Fixes for raster jank

- **`saveLayer` is the usual cause.** Widgets that can trigger it include `ShaderMask`,
  `ColorFilter`, `Chip` with a non-opaque disabled alpha, and `Text` with an overflow shader.
  Find them with DevTools; if a package calls it, ask the package owner why.
- **Opacity:** never animate an `Opacity` widget; use `AnimatedOpacity` or `FadeInImage`. For
  simple shapes or text, draw with a semi-transparent colour instead.
- **Clips:** default is `Clip.none`; use `borderRadius` instead of a clip for rounded corners; do not
  clip inside an animation (pre-clip the image); avoid `Clip.antiAliasWithSaveLayer`.
- **`RepaintBoundary`** around a subtree that repaints at a different rate from its surroundings
  (a ticking clock, a progress animation, a static complex chart beside changing content). It
  gives the subtree its own layer, which the engine may rasterise and cache once. Check the effect
  with `debugRepaintRainbowEnabled = true`; remove boundaries that do not change the picture.

## Lists and grids

- **Build lazily**: `ListView.builder` / `GridView.builder` / slivers with a builder, so only
  visible items are built. A `Column` or `ListView(children: ...)` with mostly off-screen children
  builds them all.
- Fixed or prototype item extents (`itemExtent`, `prototypeItem`) save layout work when items
  share a size (inference from the lazy-builder guidance; measure).
- Pagination and loading states: see `pagination-search-patterns` and `resilient-list-loading` if
  installed.

## Images and memory

- **Decode at display size.** `Image.network` and `Image.file` take `cacheWidth` /
  `cacheHeight` (for other providers, wrap them in `ResizeImage`), so the engine decodes at that size and the
  image cache holds the small version. A 4000 px photo in a 100 px avatar is the classic memory
  spike. On the web these parameters are ignored (the browser decodes).
- **DevTools Memory view:** **Profile Memory** (allocation by class), **Diff Snapshots** (take one
  before and after a feature, look for objects that should be gone), **Trace Instances** (which
  call stacks allocate a class). "Dart/Flutter Native" holds decoded images and file contents
  outside the Dart heap.
- Common leaks: a disposable (controller, stream subscription, animation) never `dispose`d; a
  `BuildContext` or large object captured by a closure or a static that outlives the widget.

## Heavy work: isolates

- Use an isolate when work takes longer than a frame: decoding large JSON, image processing,
  filtering big lists, compression.
- One-off job: `await Isolate.run(() => parse(data))`. `compute(fn, message)` is equivalent on
  mobile and desktop and still compiles on the web, where it runs on the main thread (Dart web has
  no isolates).
- Repeated jobs: a long-lived isolate (`Isolate.spawn` with `SendPort` / `ReceivePort`) avoids
  paying spawn and copy costs each time.
- Plugins in a background isolate: pass `RootIsolateToken.instance!` and call
  `BackgroundIsolateBinaryMessenger.ensureInitialized(token)` first. No `rootBundle`, no widgets,
  no unsolicited platform messages (a live Firestore listener will not work there).
- Mutable messages are copied; global state is per isolate.

## Startup

- `flutter run --profile --trace-startup` traces until the first frame, writes the trace to
  `build/` and exits (add `--endless-trace-buffer` for long startups).
- `--purge-persistent-cache` reproduces first-run shader compilation jank.
- Keep `main()` lean: initialise only what the first screen needs; defer the rest until after the
  first frame or until a feature needs it (inference; measure each change with `--trace-startup`).
- App size: `flutter build appbundle --analyze-size` (or `apk` / `ios`; on iOS it measures the .app, not the download) writes a
  `*-code-size-analysis_*.json` for DevTools' app size tool. Release builds can add
  `--split-debug-info` (and `--obfuscate`) to cut code size.

## Impeller

- iOS: Impeller is the only renderer; there is no switch back.
- Android: default on API 29+ devices with Vulkan; others fall back to OpenGL automatically.
  Opt out for a test with `flutter run --no-enable-impeller`; for a build, the
  `io.flutter.embedding.android.EnableImpeller` meta-data set to `false` in `AndroidManifest.xml`.
- Impeller compiles shaders at engine build time, so first-use shader jank seen on Skia mostly
  disappears. If a frame is still dark red, compare with Impeller off and report it upstream
  (`[Impeller]` issue with device, chip and a DevTools trace).

## Report

State: device, OS, build mode, flavor, Flutter version, the interaction, frame times or memory
before and after, and what was not measured. Never claim a gain measured in debug mode or on an
emulator only.

## Related skills

`riverpod-development` (narrow `select` / watch scope), `media-image-handling`,
`optimize-images`, `resilient-list-loading`, `animations`, if installed. Code-level audits:
the `app-performance-auditor` agent.
