import 'package:flutter/material.dart';
import 'package:memoria/strokes/generic_stroke.dart';
import 'package:memoria/strokes/polyline_stroke.dart';
import 'package:memoria/tools/generic_tool.dart';

class EraserTool extends Tool {
  double currentStrokeWidth;
  bool _isErasing = false;
  Offset? _currentEraserPosition;
  Offset? _hoverPosition;

  EraserTool({
    this.currentStrokeWidth = 3.0,
  }) : super(name: 'Eraser', iconPath: 'icons/eraser.png');

  bool get isErasing => _isErasing;

  void startErasing(Offset position) {
    _isErasing = true;
    _currentEraserPosition = position;
  }

  List<Stroke> updateErasing(Offset position, List<Stroke> existingStrokes) {
    if (!_isErasing) return existingStrokes;
    
    _currentEraserPosition = position;
    
    // Remove strokes that intersect with the eraser
    return existingStrokes.where((stroke) => 
        !_strokeIntersectsEraser(stroke, position)).toList();
  }

  void endErasing() {
    _isErasing = false;
    _currentEraserPosition = null;
  }

  bool _strokeIntersectsEraser(Stroke stroke, Offset eraserPos) {
    // Check if it's a PolylineStroke
    if (stroke is PolylineStroke) {
      final eraserRadius = currentStrokeWidth * 3; // Eraser is 3x the stroke width
      
      for (int i = 0; i < stroke.points.length - 1; i++) {
        final start = stroke.points[i];
        final end = stroke.points[i + 1];
        
        // Check if line segment is within eraser radius
        final distance = _distanceFromPointToLineSegment(eraserPos, start, end);
        if (distance <= eraserRadius) {
          return true;
        }
      }
      
      // Also check single points
      if (stroke.points.length == 1) {
        final distance = (eraserPos - stroke.points.first).distance;
        return distance <= eraserRadius;
      }
    }
    
    return false;
  }

  double _distanceFromPointToLineSegment(Offset point, Offset lineStart, Offset lineEnd) {
    final A = point.dx - lineStart.dx;
    final B = point.dy - lineStart.dy;
    final C = lineEnd.dx - lineStart.dx;
    final D = lineEnd.dy - lineStart.dy;

    final dot = A * C + B * D;
    final lenSq = C * C + D * D;
    
    if (lenSq == 0) {
      // Line start and end are the same point
      return (point - lineStart).distance;
    }
    
    var param = dot / lenSq;
    
    Offset closestPoint;
    if (param < 0) {
      closestPoint = lineStart;
    } else if (param > 1) {
      closestPoint = lineEnd;
    } else {
      closestPoint = Offset(
        lineStart.dx + param * C,
        lineStart.dy + param * D,
      );
    }
    
    return (point - closestPoint).distance;
  }

  void setStrokeWidth(double width) {
    currentStrokeWidth = width;
  }

  void updateHoverPosition(Offset position) {
    _hoverPosition = position;
  }

  @override
  void drawActiveStroke(Canvas canvas) {
    // Draw eraser cursor when actively erasing or hovering
    final position = _currentEraserPosition ?? _hoverPosition;
    if (position != null) {
      final eraserRadius = currentStrokeWidth * 3;
      final eraserPaint = Paint()
        ..color = Colors.grey.withOpacity(_isErasing ? 0.8 : 0.3)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0;
      
      canvas.drawCircle(position, eraserRadius, eraserPaint);
    }
  }
}
