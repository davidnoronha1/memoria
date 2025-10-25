import 'dart:async' show Timer;

import 'package:flutter/material.dart';
import 'package:memoria/ctx.dart';
import 'package:memoria/db/database.dart';
import 'package:memoria/strokes/stroke.dart';
import 'package:memoria/strokes/widget_stroke.dart';
import 'package:memoria/utils/async.dart' show Debounce;

class StrokeList {
  Set<BaseStroke> allStrokes = {};
  Set<WidgetStroke> widgetStrokes = {}; // List to hold widget strokes
  Set<BaseStroke> selectedStrokes = {}; // Currently selected strokes

  Function() forScaffoldUpdate = () {};

  Context ctx;

  StrokeList(this.ctx) {
    // _startAutoSave();
    _loadInitialStrokes();
    Timer.periodic(const Duration(seconds: 1), (timer) {
      _unloadVisibleStrokes();
    });
  }

  Set<String> lockedStrokes =
      {}; // ID of the stroke currently copied to clipboard

  Future<void> _unloadVisibleStrokes() async {
    try {
      final visibleRect = ctx.viewportRect;
      final unloadedStrokes = allStrokes
          .where(
            (stroke) =>
                !lockedStrokes.contains(stroke.sid) &&
                !visibleRect.overlaps(stroke.visualBoundingBox),
          )
          .toList();

      for (final stroke in unloadedStrokes) {
        allStrokes.remove(stroke);
        if (stroke is WidgetStroke) {
          widgetStrokes.remove(stroke);
        }
      }

      forScaffoldUpdate();
      // print('Unloaded ${unloadedStrokes.length} strokes outside the viewport');
    } catch (e) {
      throw Exception('Failed to unload visible strokes: $e');
    }
  }

  BaseStroke? getStrokeById(String sid) {
    for (final stroke in allStrokes) {
      if (stroke.sid == sid) {
        return stroke;
      }
    }
    return null; // Return null if no stroke with the given ID is found
  }

  final Debounce _debounceLoadVisibleStrokes = Debounce(
    const Duration(milliseconds: 150),
  );

  Future<void> loadVisibleStrokes() async {
    _debounceLoadVisibleStrokes.call(() async {
      await _loadVisibleStrokes();
    });
  }

  Future<void> _loadVisibleStrokes() async {
    try {
      final visibleRect = ctx.viewportRect;
      await _loadStrokesinBounds(visibleRect);
    } catch (e) {
      throw Exception('Failed to load visible strokes: $e');
    }
  }

  Future<void> _loadInitialStrokes() async {
    final radius = 5000;
    _loadStrokesinBounds(
      Rect.fromCenter(
        center: Offset.zero,
        width: radius * 2,
        height: radius * 2,
      ),
    );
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
        finalizeAndInsertStroke(
          stroke,
          insertInDb: false,
          callFinalizer: false,
        );
      }

      print(
        'Loaded ${loadedStrokes.length} strokes from database (${allStrokes.length} regular, ${widgetStrokes.length} widget)',
      );

      // Update UI if we loaded any widget strokes
      if (widgetStrokes.isNotEmpty) {
        forScaffoldUpdate();
      }
    } catch (e) {
      throw Exception('Failed to load strokes: $e');
    }
  }

  List<Widget> get widgetStrokeWidgets {
    return widgetStrokes.isEmpty
        ? []
        : widgetStrokes.map((stroke) => stroke.innerWidget).toList();
  }

  WidgetStroke getWidgetStrokeByIdx(int idx) {
    if (idx < 0 || idx >= widgetStrokes.length) {
      throw RangeError('Index out of bounds: $idx');
    }
    return widgetStrokes.elementAt(idx);
  }

  void finalizeAndInsertStroke(
    BaseStroke stroke, {
    insertInDb = true,
    callFinalizer = true,
  }) {
    if (callFinalizer) {
      stroke.finalizeStroke();
    }
    // stroke.sid = Ulid().toString(); // Generate a unique ID for the stroke
    allStrokes.add(stroke);
    if (insertInDb) {
      DatabaseContext.insertStrokeInTable(stroke);
    }

    if (stroke is WidgetStroke) {
      widgetStrokes.add(stroke);
      forScaffoldUpdate();
    }
  }

  void clear() {
    allStrokes.clear();
    widgetStrokes.clear();
    forScaffoldUpdate();
  }
}
