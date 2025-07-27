import 'dart:async';
import 'dart:ui';

import 'package:memoria/app/modifiers.dart';
import 'package:memoria/app/rendercanvas.dart';
import 'package:memoria/db/database.dart';
import 'package:memoria/strokes/widget_stroke.dart';
import 'package:memoria/tools/add_object.dart';
import 'package:memoria/tools/pencil.dart';
import 'package:memoria/tools/eraser.dart';
import 'package:memoria/tools/transform.dart' as tools;
import 'package:memoria/tools/tool.dart';
import 'package:memoria/strokes/stroke.dart';
import 'package:flutter/material.dart';
import 'package:memoria/utils/mat4.dart';

typedef CanvasOffset = Offset;
typedef ScreenOffset = Offset;

class Context {
  Tool selectedTool = Pencil(); // Default tool is Pencil
  List<Tool> toolsList = [];
  List<BaseStroke> strokes = [];
  List<WidgetStroke> widgetStrokes = []; // List to hold widget strokes
  Modifiers modifiers = Modifiers();
  Function() forScaffoldUpdate = () {};

  RenderCanvas? renderCanvas; // Reference to the render canvas for drawing
  RenderRenderCanvas? renderRenderCanvas;

  // Viewport state
  Offset offset = Offset.zero;
  double scale = 1.0;

  Context() {
    toolsList.addAll([ selectedTool, Eraser(), tools.Transform(), AddObjectTool() ]);
    // _startAutoSave();
    _loadInitialStrokes();
  }

  Rect get viewportRect {
    final mat = Matrix4.identity()
      ..translate(offset.dx, offset.dy)
      ..scale(scale, scale);
    return mat.transformRect(Rect.fromLTWH(0, 0, renderRenderCanvas?.size.width ?? 0, renderRenderCanvas?.size.height ?? 0));
  }

  bool get isTransformToolActive {
    return selectedTool is tools.Transform;
  }

  void finalizeStroke(BaseStroke stroke) {
    stroke.finalizeStroke();
    // stroke.sid = Ulid().toString(); // Generate a unique ID for the stroke
    strokes.add(stroke);
    DatabaseContext.insertStrokeInTable(stroke);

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
    return widgetStrokes[idx];
  }
  
  // Helper method to convert screen coordinates to canvas coordinates
  CanvasOffset toCanvas(ScreenOffset screenOffset)  {
    if (renderCanvas == null) {
      return screenOffset; // If renderCanvas is not set, return the original offset
    }

    // VERY HACKY
    return (screenOffset - offset) / scale; // Adjust for app bar height and apply offset and scale
  }

  ScreenOffset fromCanvas(CanvasOffset canvasOffset) {
    if (renderCanvas == null) {
      return canvasOffset; // If renderCanvas is not set, return the original offset
    }

    // VERY HACKY
    return (canvasOffset * scale) + offset; // Adjust for app bar height and apply offset and scale
  }

  void _startAutoSave() {
    Timer.periodic(Duration(seconds: 5), (timer) async {
      await _saveToDatabase();
    });
  }

  Future<void> _saveToDatabase() async {
    try {
      // Save all strokes to database
      for (final stroke in this.strokes) {
        await DatabaseContext.insertStrokeInTable(stroke);
      }
      print('Auto-saved ${this.strokes.length} strokes to database');
    } catch (e) {
      print('Error saving to database: $e');
    }
  }

  // Load strokes within a 2k x 2k radius from the center (0,0)
  Future<void> _loadInitialStrokes() async {
    try {
      const double radius = 5000.0; // 1k radius = 2k x 2k area
      List<dynamic> loadedStrokes;
      try {
        loadedStrokes = await DatabaseContext.retrieveStrokesInBounds(
          -radius, // left
          -radius, // top
          radius * 2, // width (2k)
          radius * 2, // height (2k)
        );
      } catch (e) {
        print('Error loading initial strokes: $e');
        return; // Exit if we can't load strokes
      }
      
      // Separate regular strokes from widget strokes
      for (final stroke in loadedStrokes) {
        if (stroke is BaseStroke) {
          if (stroke.isWidget && stroke is WidgetStroke) {
            widgetStrokes.add(stroke);
          } else {
            strokes.add(stroke);
          }
        } else {
          print('Unknown stroke type: ${stroke.runtimeType}');
        }
      }
      
      print('Loaded ${loadedStrokes.length} strokes from database (${strokes.length} regular, ${widgetStrokes.length} widget)');
      
      // Update UI if we loaded any widget strokes
      if (widgetStrokes.isNotEmpty) {
        forScaffoldUpdate();
      }
    } catch (e) {
      throw Exception('Failed to load initial strokes: $e');
    }
  }
}