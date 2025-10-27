import 'dart:async';

import 'package:memoria/lifecycle/stroke_list.dart';
import 'package:memoria/lifecycle/toolbelt.dart';
import 'package:memoria/ui/pdf_panel.dart';
import 'package:memoria/ui/rendercanvas.dart';
import 'package:memoria/db/database.dart';
import 'package:memoria/strokes/widget_stroke.dart';
import 'package:memoria/strokes/stroke.dart';
import 'package:flutter/material.dart';
import 'package:memoria/utils/async.dart';
import 'package:memoria/utils/mat4.dart';

typedef CanvasOffset = Offset;
typedef ScreenOffset = Offset;

class Context {
 
  Toolbelt toolbelt = Toolbelt();
  late StrokeList strokes;

  bool windowVisible = true;

  PDFViewerState? pdfViewer; // Context for PDF viewer
  int loadedPDFAssetId = -1; // Asset ID of the currently loaded PDF
  

  RenderCanvas? renderCanvas; // Reference to the render canvas for drawing
  RenderRenderCanvas? renderRenderCanvas;

  // Viewport state
  Offset offset = Offset.zero;
  double scale = 1.0;

  Context() {
    strokes = StrokeList(this);
  }

  void undo() {
    DatabaseContext.undoLastAction();
    strokes.unloadVisibleStrokes(force: true);
  }

  void redo() {
    DatabaseContext.redoLatestAction();
    strokes.unloadVisibleStrokes(force: true);
  }


  Rect get viewportRect {
    final mat = Matrix4.inverted(
      Matrix4.identity()
        ..translate(offset.dx, offset.dy)
        ..scale(scale, scale),
    );
    final viewport = mat.transformRect(
      Rect.fromLTWH(
        0,
        0,
        renderRenderCanvas?.size.width ?? 0,
        renderRenderCanvas?.size.height ?? 0,
      ),
    );
    return viewport;
  }




  // Helper method to convert screen coordinates to canvas coordinates
  CanvasOffset toCanvas(ScreenOffset screenOffset) {
    // if (renderCanvas == null) {
    // return screenOffset; // If renderCanvas is not set, return the original offset
    // }

    final mat = Matrix4.inverted(
      Matrix4.identity()
        ..translate(offset.dx, offset.dy)
        ..scale(scale),
    );

    // VERY HACKY
    return mat.transformPoint(
      screenOffset,
    ); // Adjust for app bar height and apply offset and scale
  }

  ScreenOffset fromCanvas(CanvasOffset canvasOffset) {
    // if (renderCanvas == null) {
    // return canvasOffset; // If renderCanvas is not set, return the original offset
    // }

    final mat = Matrix4.identity()
      ..translate(offset.dx, offset.dy)
      ..scale(scale);

    // VERY HACKY
    return mat.transformPoint(
      canvasOffset,
    ); // Adjust for app bar height and apply offset and scale
  }


  void onViewportChanged() {
    strokes.loadVisibleStrokes();
  }

}
