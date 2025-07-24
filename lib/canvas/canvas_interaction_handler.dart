import 'dart:async';
import 'package:flutter/material.dart';
import 'package:memoria/tools/pen_tool.dart';
import 'package:memoria/tools/eraser_tool.dart';
import 'package:memoria/tools/transform_tool.dart';
import 'package:memoria/strokes/image_stroke.dart';
import 'package:memoria/canvas/stroke_manager.dart';
import 'package:memoria/canvas/viewport_manager.dart';
import 'package:memoria/ui/app_bar.dart';


class CanvasInteractionHandler {
  final PenTool penTool;
  final EraserTool eraserTool;
  final TransformTool transformTool;
  final StrokeManager strokeManager;
  final ViewportManager viewportManager;
  final TransformationController transformationController;
  final VoidCallback onStateChanged;
  final Function(int) onStrokeCountChanged;
  
  bool _isPanning = false;
  ToolType _selectedTool = ToolType.pen;
  Timer? _databaseWriteTimer;

  CanvasInteractionHandler({
    required this.penTool,
    required this.eraserTool,
    required this.transformTool,
    required this.strokeManager,
    required this.viewportManager,
    required this.transformationController,
    required this.onStateChanged,
    required this.onStrokeCountChanged,
  }) {
    // Start the timer to periodically write local state to the database
    _startDatabaseWriteTimer();
  }

  void _startDatabaseWriteTimer() {
    _databaseWriteTimer = Timer.periodic(Duration(seconds: 5), (timer) async {
      try {
        await strokeManager.writeLocalStateToDatabase();
        print('Local state written to database.');
      } catch (e) {
        print('Error writing local state to database: $e');
      }
    });
  }

  void dispose() {
    _databaseWriteTimer?.cancel();
  }

  bool get isPanning => _isPanning;
  ToolType get selectedTool => _selectedTool;

  void setSelectedTool(ToolType tool) {
    _selectedTool = tool;
  }

  void handlePointerDown(PointerDownEvent event, BuildContext context) {
    if (event.buttons == 2) {
      _isPanning = true;
      onStateChanged();

      // Load new strokes from the database when panning
      strokeManager.loadStrokesFromDatabase();
    } else if (event.buttons == 1 && !_isPanning) {
      final canvasPos = viewportManager.globalToCanvasPosition(
        event.localPosition, 
        transformationController
      );
      startDrawing(canvasPos);
    }
  }

  void handlePointerMove(PointerMoveEvent event, BuildContext context) {
    if (_isPanning && event.buttons == 2) {
      // Handle panning with right mouse button
      final delta = event.delta;
      final matrix = transformationController.value.clone();
      matrix.translate(delta.dx, delta.dy);
      transformationController.value = matrix;
    } else if (event.buttons == 1 && !_isPanning) {
      // Handle drawing with left mouse button
      final canvasPos = viewportManager.globalToCanvasPosition(
        event.localPosition, 
        transformationController
      );
      updateDrawing(canvasPos);
    }
  }

  Future<void> handlePointerUp(PointerUpEvent event, BuildContext context) async {
    if (_isPanning) {
      _isPanning = false;
      onStateChanged();
      
      // Check if we need to reload visible strokes after panning
      return; // Let the main canvas handle viewport reload
    } else {
      await endDrawing();
    }
  }

  void startDrawing(Offset position) {
    if (_selectedTool == ToolType.pen) {
      penTool.startDrawing(position);
    } else if (_selectedTool == ToolType.eraser) {
      eraserTool.startErasing(position);
    } else if (_selectedTool == ToolType.transform) {
      transformTool.startTransform(position, strokeManager.allStrokes);
    }
    onStateChanged();
  }

  void updateDrawing(Offset position) {
    if (_selectedTool == ToolType.pen && penTool.isDrawing) {
      penTool.updateDrawing(position);
    } else if (_selectedTool == ToolType.eraser && eraserTool.isErasing) {
      // For erasing, work on all strokes (database + local)
      final allStrokes = strokeManager.allStrokes;
      final resultStrokes = eraserTool.updateErasing(position, allStrokes);
      
      // Separate the results back into database and local strokes
      strokeManager.separateStrokesAfterErasing(resultStrokes);
    } else if (_selectedTool == ToolType.transform && transformTool.hasSelectedStroke) {
      transformTool.updateTransform(position);
    }
    onStateChanged();
  }

  Future<void> endDrawing() async {
    if (_selectedTool == ToolType.pen) {
      final completedStroke = penTool.endDrawing();
      if (completedStroke != null) {
        // Add to local strokes only
        strokeManager.addLocalStroke(completedStroke);
        onStateChanged();
      }
    } else if (_selectedTool == ToolType.eraser) {
      eraserTool.endErasing();
      onStateChanged();

      // Modify local state only
      strokeManager.updateLocalStateAfterErase();
    } else if (_selectedTool == ToolType.transform) {
      transformTool.endTransform();
    }
  }

  Future<void> handleImageDrop(ImageStroke imageStroke, BuildContext context) async {
    try {
      imageStroke.setOnImageLoadedCallback(onStateChanged);
      await imageStroke.preload();
      strokeManager.addLocalStroke(imageStroke);
      onStateChanged();
    } catch (e) {
      print('Error handling image drop: $e');
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading image: $e')),
        );
      }
    }
  }
}
