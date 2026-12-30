# Memoria

An infinite-canvas handwriting and notes app built with Flutter. Strokes,
images, text boxes and PDFs live on one pannable, zoomable canvas. Every
object is saved straight to a local SQLite database, which provides
viewport-based loading and persistent undo/redo.

> Status: work in progress / experimental. The core canvas, tools and
> storage work. Several features are still incomplete (see
> [Known gaps](#known-gaps)).

<!-- TODO: add a screenshot or GIF of the canvas with handwriting, an image
     and the PDF side panel -->

## Features

- **Infinite canvas.** On desktop, the scroll wheel zooms and
  right-click drag pans. On mobile, touch gestures pan and zoom, and only
  the stylus draws.
- **Tools.** Pencil (with stroke width and colour pickers), eraser, lasso
  selection, transform (move/scale a selection), add object (an image
  from a file picker, or an editable text box) and clear canvas.
- **Images.** You can drop or paste images onto the canvas. Image data is
  stored once as a deduplicated asset, keyed by an xxh3 content hash, and
  can be AVIF-encoded.
- **PDF side panel.** Drop a PDF onto the canvas and it opens in a
  resizable split view next to your notes (Syncfusion PDF viewer). The PDF
  is stored as an asset in the same database.
- **Copy/paste of selections.** Ctrl+C on a lasso selection writes a PNG
  rendering and a JSON description to the system clipboard. Ctrl+V pastes
  the selection back at the cursor.
- **Undo/redo stored in the database.** Every edit adds a matching
  undo/redo SQL pair to an `ACTION_LOG` table (capped at 100 entries), so
  the history survives restarts.

## How it works

- **Storage model.** A `STROKES` registry table holds one row per
  object. Each stroke type has its own table (`POLYLINE_STROKES`,
  `IMAGE_STROKES`, `BCURVE_STROKES`, `GENERIC_WIDGET_STROKES`). Each of
  those stores a 4×4 transform matrix and a bounding box, both as BLOBs.
  The bounding box is also split into indexed `REAL` columns. Point lists
  are packed into compact binary BLOBs (`lib/utils/bin.dart`). The
  schema is in `lib/db/tbl_create.dart`.
- **Viewport culling.** When the viewport changes, a single `UNION ALL`
  query fetches only the objects whose bounding boxes intersect the
  visible rectangle (`DatabaseContext.retrieveStrokesInBounds`). Loading
  and unloading is throttled (`lib/lifecycle/stroke_list.dart`).
- **Custom rendering.** The canvas is a custom `MultiChildRenderObjectWidget`
  / `RenderBox` (`lib/ui/rendercanvas.dart`). It paints vector strokes
  directly and lays out interactive widget strokes, such as text boxes, as
  real Flutter children.
- **Offline stroke compression.** The companion tool
  [memoria-optimizer](https://github.com/davidnoronha1/memoria-optimizer)
  (Rust) works on this database. It simplifies polylines with
  Ramer–Douglas–Peucker, fits cubic Bézier curves, and writes them to
  `BCURVE_STROKES` with a `REPLACES_SID` link. Memoria then hides the
  original polyline and renders the curve (`lib/strokes/bstroke.dart`).

## Tech stack

Flutter / Dart 3.8, sqflite + sqflite_common_ffi (SQLite on desktop),
super_clipboard, desktop_drop, file_picker, syncfusion_flutter_pdfviewer,
flutter_avif, xxh3, ulid, vector_math.

## Project structure

```
lib/
  main.dart, drawing_canvas.dart   app entry and main layout (canvas + PDF split)
  ctx.dart                         shared app context: viewport, toolbelt, strokes
  db/                              SQLite schema, queries, undo/redo log, asset loader
  lifecycle/                       stroke list (viewport loading) and toolbelt
  strokes/                         stroke types: polyline, Bézier, image, group, text/widget
  tools/                           pencil, eraser, lasso, transform, add object, clear
  ui/                              render canvas, desktop/mobile input handling, app bar, PDF panel
  utils/                           binary packing, matrix/math helpers, AVIF helper
clip.html                          standalone browser page for inspecting clipboard images (dev aid)
```

## Running

Requires the Flutter SDK (Dart >= 3.8.1).

```bash
flutter pub get
flutter run -d linux      # or windows / macos / android / ios
```

Linux and Windows use the `sqflite_common_ffi` backend. The database
(`memoria.db`) path is printed at startup. The app has mostly been
developed on desktop.

## Known gaps

- Bézier (`BCURVE`) strokes are only created by the external optimizer,
  and their in-app rendering/editing is still being worked on.
- The "Create Nested Canvas" app-bar button is a placeholder (it
  currently calls redo).
- `test/widget_test.dart` is still the default Flutter counter test and
  does not test this app.
- The application ID is still the Flutter default `com.example.memoria`.
