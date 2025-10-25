import 'package:flutter/material.dart';
import 'package:memoria/ctx.dart';
import 'package:memoria/tools/tool.dart';
import 'package:memoria/strokes/stroke.dart';
import 'package:memoria/strokes/group_stroke.dart';
import 'package:memoria/tools/transform.dart' as tools;

class LassoTool extends Tool {
  final Path _lassoPath = Path();
  bool _isActive = false;
  bool _hasPath = false; // Track if path has any content
  Offset? _firstPoint; // Store first point for closing the path
  Set<BaseStroke> _selectedStrokes = {}; // Use BaseStroke to handle both strokes and widget strokes

  LassoTool();

  @override
  String get toolName => 'Lasso';

  @override
  Widget getToolButton(Context ctx) {
    return IconButton(
      icon: Icon(
        Icons.gesture,
        color: ctx.toolbelt.selectedTool == this ? Colors.blue : null,
      ),
      onPressed: () {
        ctx.toolbelt.selectedTool = this;
        // Clear any existing selection when switching to lasso tool
        ctx.strokes.selectedStrokes = _selectedStrokes;
        _selectedStrokes.clear();
        _lassoPath.reset();
        _hasPath = false;
        _firstPoint = null;
      },
      tooltip: toolName,
    );
  }

  @override
  void onPanStart(Context ctx, Offset screenPosition, Offset canvasPosition) {
    _lassoPath.reset();
    _selectedStrokes.clear();
    _isActive = true;
    _hasPath = true;
    _firstPoint = canvasPosition;
    _lassoPath.moveTo(canvasPosition.dx, canvasPosition.dy);
  }

  @override
  void onPanUpdate(Context ctx, Offset screenPosition, Offset canvasPosition) {
    if (_isActive) {
      _lassoPath.lineTo(canvasPosition.dx, canvasPosition.dy);
    }
  }

  @override
  void onPanEnd(Context ctx) {
    if (_isActive && _hasPath && _firstPoint != null) {
      // Close the path by connecting back to the start
      _lassoPath.lineTo(_firstPoint!.dx, _firstPoint!.dy);
      _lassoPath.close();
      
      // Find strokes that intersect with the lasso path
      _selectedStrokes = _findStrokesInLasso(ctx).toSet();
      
      // Highlight selected strokes (you can implement visual feedback here)
      print('Selected ${_selectedStrokes.length} strokes with lasso');
      
      // If we have selected strokes, create a GroupStroke and switch to transform tool
      if (_selectedStrokes.isNotEmpty) {
        // Create a GroupStroke with the selected strokes
        final groupStroke = SelectionStroke(
          ctx: ctx,
          members: _selectedStrokes.toList(),
        );
        
        // Find the transform tool and switch to it
        final transformTool = ctx.toolbelt.tools.whereType<tools.TransformTool>().firstOrNull;
        if (transformTool != null) {
          ctx.toolbelt.selectedTool = transformTool;
          transformTool.selectedStroke = groupStroke;
        }
      }
      
      // Store selection in context for other tools to use
      ctx.strokes.selectedStrokes = _selectedStrokes;
    }
    
    _isActive = false;
    // Keep the lasso path visible briefly, then clear it
    Future.delayed(const Duration(milliseconds: 500), () {
      _lassoPath.reset();
      _hasPath = false;
      _firstPoint = null;
    });
  }

  List<BaseStroke> _findStrokesInLasso(Context ctx) {
    final selectedStrokes = <BaseStroke>[];
    
    // Check all strokes (both regular and widget strokes)
    final allStrokes = ctx.strokes.allStrokes;
    
    for (final stroke in allStrokes) {
      if (_isStrokeInLasso(stroke)) {
        selectedStrokes.add(stroke);
      }
    }
    
    return selectedStrokes;
  }

  bool _isStrokeInLasso(BaseStroke stroke) {
    final vbb = stroke.visualBoundingBox;
    return _lassoPath.contains(Offset(vbb.center.dx, vbb.center.dy));
  }


  @override
  void drawActive(Canvas canvas, Size size, Context ctx) {
    if (_hasPath) {
      // Draw the lasso path
      final paint = Paint()
        ..color = Colors.blue.withOpacity(0.7)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..strokeCap = StrokeCap.round;
      
      canvas.drawPath(_lassoPath, paint);
      
      // Draw a semi-transparent fill if the lasso is closed
      if (!_isActive && _hasPath) {
        final fillPaint = Paint()
          ..color = Colors.blue.withOpacity(0.1)
          ..style = PaintingStyle.fill;
        
        canvas.drawPath(_lassoPath, fillPaint);
      }
    }

  }

  // Method to get currently selected strokes
  Set<BaseStroke> get selectedStrokes => Set.unmodifiable(_selectedStrokes);
  
  // Method to clear selection
  void clearSelection() {
    _selectedStrokes.clear();
    _lassoPath.reset();
    _hasPath = false;
    _firstPoint = null;
  }
  
  // Method to check if tool is currently drawing a lasso
  bool get isDrawing => _isActive;
}
