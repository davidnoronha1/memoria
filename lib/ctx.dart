import 'dart:async';

import 'package:memoria/app/modifiers.dart';
import 'package:memoria/app/pdf_panel.dart';
import 'package:memoria/app/rendercanvas.dart';
import 'package:memoria/db/database.dart';
import 'package:memoria/strokes/widget_stroke.dart';
import 'package:memoria/tools/add_object.dart';
import 'package:memoria/tools/clear_canvas.dart';
import 'package:memoria/tools/pencil.dart';
import 'package:memoria/tools/eraser.dart';
import 'package:memoria/tools/lasso_tool.dart';
import 'package:memoria/tools/transform.dart' as tools;
import 'package:memoria/tools/tool.dart';
import 'package:memoria/strokes/stroke.dart';
import 'package:flutter/material.dart';
import 'package:memoria/utils/async.dart';
import 'package:memoria/utils/mat4.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

typedef CanvasOffset = Offset;
typedef ScreenOffset = Offset;

class Context {
  Tool selectedTool = Pencil(); // Default tool is Pencil
  Set<Tool> toolsList = {};
  Set<BaseStroke> strokes = {};
  Set<WidgetStroke> widgetStrokes = {}; // List to hold widget strokes
  Set<BaseStroke> selectedStrokes = {}; // Currently selected strokes
  Modifiers modifiers = Modifiers();
  
  PDFViewerState? pdfViewer; // Context for PDF viewer
  int loadedPDFAssetId = -1; // Asset ID of the currently loaded PDF
  Function() forScaffoldUpdate = () {};

  RenderCanvas? renderCanvas; // Reference to the render canvas for drawing
  RenderRenderCanvas? renderRenderCanvas;

  // Viewport state
  Offset offset = Offset.zero;
  double scale = 1.0;
  Set<String> lockedStrokes = {}; // ID of the stroke currently copied to clipboard

  Context() {
    toolsList.addAll([ selectedTool, ClearTool(), Eraser(), tools.TransformTool(), AddObjectTool(), LassoTool() ]);
    // _startAutoSave();
    _loadInitialStrokes();
    Timer.periodic(const Duration(seconds: 1), (timer) {
      _unloadVisibleStrokes();
    });
  }

  void clearCanvas() {
    DatabaseContext.clearAllStrokes();
    strokes.clear();
    widgetStrokes.clear();
    forScaffoldUpdate();
  }

  Rect get viewportRect {
    final mat = Matrix4.inverted(Matrix4.identity()
      ..translate(offset.dx, offset.dy)
      ..scale(scale, scale));
    final viewport = mat.transformRect(Rect.fromLTWH(0, 0, renderRenderCanvas?.size.width ?? 0, renderRenderCanvas?.size.height ?? 0));
    return viewport;
  }

  bool get isTransformToolActive {
    return selectedTool is tools.TransformTool;
  }

  List<String> drawWhiteList = [];
  bool wantDrawStroke(String sid) {
    return drawWhiteList.isEmpty || drawWhiteList.contains(sid);
  }

  void finalizeAndInsertStroke(BaseStroke stroke, { insertInDb = true, callFinalizer = true }) {
    if  (callFinalizer) {
      stroke.finalizeStroke();
    }
    // stroke.sid = Ulid().toString(); // Generate a unique ID for the stroke
    strokes.add(stroke);
    if (insertInDb) {
      DatabaseContext.insertStrokeInTable(stroke);
    }

    if (stroke.isWidget) {
      widgetStrokes.add(stroke as WidgetStroke);
      forScaffoldUpdate();
    }

    
  }

  List<Widget> get widgetStrokeWidgets {
    return widgetStrokes.isEmpty ? [] : widgetStrokes.map((stroke) => stroke.innerWidget).toList();
  }

  WidgetStroke getWidgetStrokeByIdx(int idx) {
    if (idx < 0 || idx >= widgetStrokes.length) {
      throw RangeError('Index out of bounds: $idx');
    }
    return widgetStrokes.elementAt(idx);
  }
  
  // Helper method to convert screen coordinates to canvas coordinates
  CanvasOffset toCanvas(ScreenOffset screenOffset)  {
    // if (renderCanvas == null) {
      // return screenOffset; // If renderCanvas is not set, return the original offset
    // }

    final mat = Matrix4.inverted(Matrix4.identity()
      ..translate(offset.dx, offset.dy)
      ..scale(scale));

    // VERY HACKY
    return mat.transformPoint(screenOffset); // Adjust for app bar height and apply offset and scale
  }

  ScreenOffset fromCanvas(CanvasOffset canvasOffset) {
    // if (renderCanvas == null) {
      // return canvasOffset; // If renderCanvas is not set, return the original offset
    // }

    final mat = Matrix4.identity()
      ..translate(offset.dx, offset.dy)
      ..scale(scale);

    // VERY HACKY
    return mat.transformPoint(canvasOffset); // Adjust for app bar height and apply offset and scale
  }

  final Debounce _debounceLoadVisibleStrokes = Debounce(const Duration(milliseconds: 150));

  void onViewportChanged() {
    _debounceLoadVisibleStrokes.call(() {
      _loadVisibleStrokes();
      // _unloadVisibleStrokes();
    });
  }

  Future<void> _unloadVisibleStrokes() async {
    try {
      final visibleRect = viewportRect;
      final unloadedStrokes = strokes.where((stroke) => !lockedStrokes.contains(stroke.sid) && !visibleRect.overlaps(stroke.visualBoundingBox)).toList();
      
      for (final stroke in unloadedStrokes) {
        strokes.remove(stroke);
        if (stroke.isWidget) {
          widgetStrokes.remove(stroke as WidgetStroke);
        }
      }
      
      forScaffoldUpdate();
      // print('Unloaded ${unloadedStrokes.length} strokes outside the viewport');
    } catch (e) {
      throw Exception('Failed to unload visible strokes: $e');
    }
  }

  BaseStroke? getStrokeById(String sid) {
    for (final stroke in strokes) {
      if (stroke.sid == sid) {
        return stroke;
      }
    }
    return null; // Return null if no stroke with the given ID is found
  }

  Future<void> _loadVisibleStrokes() async {
    try {
      final visibleRect = viewportRect;
      await _loadStrokesinBounds(visibleRect);
    } catch (e) {
      throw Exception('Failed to load visible strokes: $e');
    }
  }

  Future<void> _loadInitialStrokes() async {
    final radius = 5000;
    _loadStrokesinBounds(Rect.fromCenter(center: Offset.zero, width: radius * 2, height: radius * 2));
  }

  // Load strokes within a 2k x 2k radius from the center (0,0)
  Future<void> _loadStrokesinBounds(Rect bounds) async {
    try {
      List<dynamic> loadedStrokes;
      try {
        loadedStrokes = await DatabaseContext.retrieveStrokesInBounds(
          bounds.left,
          bounds.top,
          bounds.width,
          bounds.height,
        );
      } catch (e) {
        print('Error loading initial strokes: $e');
        return; // Exit if we can't load strokes
      }
      
      // Separate regular strokes from widget strokes
      for (final stroke in loadedStrokes) {
        finalizeAndInsertStroke(stroke, insertInDb: false, callFinalizer: false);
      }
      
      print('Loaded ${loadedStrokes.length} strokes from database (${strokes.length} regular, ${widgetStrokes.length} widget)');
      
      // Update UI if we loaded any widget strokes
      if (widgetStrokes.isNotEmpty) {
        forScaffoldUpdate();
      }
    } catch (e) {
      throw Exception('Failed to load strokes: $e');
    }
  }
}