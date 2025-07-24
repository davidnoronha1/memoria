import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:memoria/strokes/generic_stroke.dart';
import 'package:memoria/strokes/polyline_stroke.dart';
import 'package:memoria/strokes/image_stroke.dart';
import 'package:memoria/tools/generic_tool.dart';

class TransformTool extends Tool {
  Stroke? _selectedStroke;
  Matrix4? _originalTransform;
  Offset? _initialTouchPoint;
  Offset? _transformCenter;
  TransformMode _currentMode = TransformMode.none;
  final List<TransformHandle> _handles = [];

  TransformTool() : super(name: 'Transform', iconPath: 'assets/transform_icon.png');

  bool get hasSelectedStroke => _selectedStroke != null;
  Stroke? get selectedStroke => _selectedStroke;
  List<TransformHandle> get handles => _handles;

  @override
  void use() {
    // Transform tool is activated when selected
  }

  void startTransform(Offset position, List<Stroke> allStrokes, [Matrix4? viewportTransform]) {
    // First, check if we're clicking on a transform handle
    if (_selectedStroke != null) {
      final handle = getHandleAtPosition(position, viewportTransform);
      if (handle != null) {
        _currentMode = handle.mode;
        _initialTouchPoint = position;
        _originalTransform = _selectedStroke!.transformationMatrix?.clone() ?? Matrix4.identity();
        return;
      }
    }

    // If not clicking on a handle, try to select a new stroke
    _selectStrokeAtPosition(position, allStrokes);
  }

  void updateTransform(Offset position) {
    if (_selectedStroke == null || _initialTouchPoint == null || _originalTransform == null) return;

    final delta = position - _initialTouchPoint!;
    final center = _transformCenter ?? Offset.zero;

    switch (_currentMode) {
      case TransformMode.move:
        _applyTranslation(delta);
        break;
      case TransformMode.scale:
        _applyScaling(position, center);
        break;
      case TransformMode.rotate:
        _applyRotation(position, center);
        break;
      case TransformMode.scaleCorner:
        _applyCornerScaling(position, center);
        break;
      case TransformMode.none:
        break;
    }
  }

  void endTransform() {
    _currentMode = TransformMode.none;
    _initialTouchPoint = null;
    _originalTransform = null;
  }

  void clearSelection() {
    _selectedStroke = null;
    _handles.clear();
    _currentMode = TransformMode.none;
  }

  void _selectStrokeAtPosition(Offset position, List<Stroke> allStrokes) {
    // Clear previous selection
    clearSelection();

    // Find the topmost stroke at this position
    for (int i = allStrokes.length - 1; i >= 0; i--) {
      final stroke = allStrokes[i];
      if (_isPointInStroke(position, stroke)) {
        _selectedStroke = stroke;
        _setupTransformHandles();
        break;
      }
    }
  }

  bool _isPointInStroke(Offset point, Stroke stroke) {
    if (stroke is PolylineStroke) {
      return _isPointInPolyline(point, stroke);
    } else if (stroke is ImageStroke) {
      return _isPointInImage(point, stroke);
    }
    return false;
  }

  bool _isPointInPolyline(Offset point, PolylineStroke stroke) {
    // Check if point is near any line segment
    const double tolerance = 10.0;
    
    final points = stroke.points;
    if (points.length < 2) return false;

    // Transform the click point to stroke's local coordinate system
    Offset localPoint = point;
    if (stroke.transformationMatrix != null) {
      final inverse = Matrix4.inverted(stroke.transformationMatrix!);
      localPoint = MatrixUtils.transformPoint(inverse, point);
    }

    for (int i = 0; i < points.length - 1; i++) {
      final p1 = points[i];
      final p2 = points[i + 1];
      
      if (_distanceToLineSegment(localPoint, p1, p2) <= tolerance) {
        return true;
      }
    }
    return false;
  }

  bool _isPointInImage(Offset point, ImageStroke stroke) {
    // Transform the click point to image's local coordinate system
    Offset localPoint = point;
    if (stroke.transformationMatrix != null) {
      final inverse = Matrix4.inverted(stroke.transformationMatrix!);
      localPoint = MatrixUtils.transformPoint(inverse, point);
    }

    // Check if local point is within the original image bounds
    final bounds = Rect.fromLTWH(
      stroke.position.dx, 
      stroke.position.dy, 
      stroke.renderedWidth, 
      stroke.renderedHeight
    );
    return bounds.contains(localPoint);
  }

  Rect _getTransformedBounds(ImageStroke stroke) {
    // Start with original bounds
    final originalBounds = Rect.fromLTWH(
      stroke.position.dx,
      stroke.position.dy,
      stroke.renderedWidth,
      stroke.renderedHeight,
    );

    // Transform the bounds if transformation matrix exists
    if (stroke.transformationMatrix != null) {
      return _transformBounds(originalBounds, stroke.transformationMatrix!);
    }

    return originalBounds;
  }

  void _setupTransformHandles() {
    _handles.clear();
    if (_selectedStroke == null) return;

    Rect bounds;
    if (_selectedStroke is ImageStroke) {
      bounds = _getTransformedBounds(_selectedStroke as ImageStroke);
    } else if (_selectedStroke is PolylineStroke) {
      bounds = _getPolylineBounds(_selectedStroke as PolylineStroke);
    } else {
      return;
    }

    _transformCenter = bounds.center;

    // Corner handles for scaling
    _handles.add(TransformHandle(bounds.topLeft, TransformMode.scaleCorner));
    _handles.add(TransformHandle(bounds.topRight, TransformMode.scaleCorner));
    _handles.add(TransformHandle(bounds.bottomLeft, TransformMode.scaleCorner));
    _handles.add(TransformHandle(bounds.bottomRight, TransformMode.scaleCorner));

    // Edge handles for scaling
    _handles.add(TransformHandle(Offset(bounds.center.dx, bounds.top), TransformMode.scale));
    _handles.add(TransformHandle(Offset(bounds.center.dx, bounds.bottom), TransformMode.scale));
    _handles.add(TransformHandle(Offset(bounds.left, bounds.center.dy), TransformMode.scale));
    _handles.add(TransformHandle(Offset(bounds.right, bounds.center.dy), TransformMode.scale));

    // Rotation handle
    _handles.add(TransformHandle(
      Offset(bounds.center.dx, bounds.top - 30), 
      TransformMode.rotate
    ));

    // Move handle (center)
    _handles.add(TransformHandle(bounds.center, TransformMode.move));
  }

  Rect _getPolylineBounds(PolylineStroke stroke) {
    if (stroke.points.isEmpty) return Rect.zero;

    // Calculate bounds from original points
    double minX = stroke.points.first.dx;
    double minY = stroke.points.first.dy;
    double maxX = stroke.points.first.dx;
    double maxY = stroke.points.first.dy;

    for (final point in stroke.points) {
      minX = math.min(minX, point.dx);
      minY = math.min(minY, point.dy);
      maxX = math.max(maxX, point.dx);
      maxY = math.max(maxY, point.dy);
    }

    final originalBounds = Rect.fromLTRB(minX, minY, maxX, maxY);

    // Transform the bounds if transformation matrix exists
    if (stroke.transformationMatrix != null) {
      return _transformBounds(originalBounds, stroke.transformationMatrix!);
    }

    return originalBounds;
  }

  TransformHandle? _getHandleAtPosition(Offset position) {
    const double handleTolerance = 15.0;
    
    for (final handle in _handles) {
      if ((handle.position - position).distance <= handleTolerance) {
        return handle;
      }
    }
    return null;
  }

  TransformHandle? getHandleAtPosition(Offset position, Matrix4? viewportTransform) {
    double handleTolerance = 15.0;
    
    // Adjust tolerance based on zoom level for better user experience
    if (viewportTransform != null) {
      final scale = _getScaleFromMatrix(viewportTransform);
      handleTolerance = 15.0 / scale;
    }
    
    for (final handle in _handles) {
      if ((handle.position - position).distance <= handleTolerance) {
        return handle;
      }
    }
    return null;
  }

  void _applyTranslation(Offset delta) {
    if (_selectedStroke == null) return;

    final translation = Matrix4.translationValues(delta.dx, delta.dy, 0);
    _selectedStroke!.transformationMatrix = translation * _originalTransform!;
    _setupTransformHandles(); // Update handle positions
  }

  void _applyScaling(Offset currentPosition, Offset center) {
    if (_selectedStroke == null || _initialTouchPoint == null) return;

    final initialDistance = (_initialTouchPoint! - center).distance;
    final currentDistance = (currentPosition - center).distance;
    
    if (initialDistance == 0) return;
    
    final scaleFactor = currentDistance / initialDistance;
    
    final translation1 = Matrix4.translationValues(-center.dx, -center.dy, 0);
    final scale = Matrix4.diagonal3Values(scaleFactor, scaleFactor, 1);
    final translation2 = Matrix4.translationValues(center.dx, center.dy, 0);
    
    _selectedStroke!.transformationMatrix = translation2 * scale * translation1 * _originalTransform!;
    _setupTransformHandles(); // Update handle positions
  }

  void _applyCornerScaling(Offset currentPosition, Offset center) {
    if (_selectedStroke == null || _initialTouchPoint == null) return;

    final initialVector = _initialTouchPoint! - center;
    final currentVector = currentPosition - center;
    
    if (initialVector.dx == 0 || initialVector.dy == 0) return;
    
    final scaleX = currentVector.dx / initialVector.dx;
    final scaleY = currentVector.dy / initialVector.dy;
    
    final translation1 = Matrix4.translationValues(-center.dx, -center.dy, 0);
    final scale = Matrix4.diagonal3Values(scaleX, scaleY, 1);
    final translation2 = Matrix4.translationValues(center.dx, center.dy, 0);
    
    _selectedStroke!.transformationMatrix = translation2 * scale * translation1 * _originalTransform!;
    _setupTransformHandles(); // Update handle positions
  }

  void _applyRotation(Offset currentPosition, Offset center) {
    if (_selectedStroke == null || _initialTouchPoint == null) return;

    final initialAngle = math.atan2(
      _initialTouchPoint!.dy - center.dy,
      _initialTouchPoint!.dx - center.dx
    );
    final currentAngle = math.atan2(
      currentPosition.dy - center.dy,
      currentPosition.dx - center.dx
    );
    
    final deltaAngle = currentAngle - initialAngle;
    
    final translation1 = Matrix4.translationValues(-center.dx, -center.dy, 0);
    final rotation = Matrix4.rotationZ(deltaAngle);
    final translation2 = Matrix4.translationValues(center.dx, center.dy, 0);
    
    _selectedStroke!.transformationMatrix = translation2 * rotation * translation1 * _originalTransform!;
    _setupTransformHandles(); // Update handle positions
  }

  Offset _transformPoint(Offset point, Matrix4? transform) {
    if (transform == null) return point;
    return MatrixUtils.transformPoint(transform, point);
  }

  Rect _transformBounds(Rect bounds, Matrix4 transform) {
    // Transform all four corners of the rectangle
    final corners = [
      bounds.topLeft,
      bounds.topRight,
      bounds.bottomLeft,
      bounds.bottomRight,
    ];

    final transformedCorners = corners.map((corner) => 
        MatrixUtils.transformPoint(transform, corner)).toList();

    double minX = transformedCorners.first.dx;
    double minY = transformedCorners.first.dy;
    double maxX = transformedCorners.first.dx;
    double maxY = transformedCorners.first.dy;

    for (final corner in transformedCorners) {
      minX = math.min(minX, corner.dx);
      minY = math.min(minY, corner.dy);
      maxX = math.max(maxX, corner.dx);
      maxY = math.max(maxY, corner.dy);
    }

    return Rect.fromLTRB(minX, minY, maxX, maxY);
  }

  double _distanceToLineSegment(Offset point, Offset start, Offset end) {
    final A = point.dx - start.dx;
    final B = point.dy - start.dy;
    final C = end.dx - start.dx;
    final D = end.dy - start.dy;

    final dot = A * C + B * D;
    final lenSq = C * C + D * D;
    
    if (lenSq == 0) return (point - start).distance;
    
    final param = dot / lenSq;
    
    Offset closest;
    if (param < 0) {
      closest = start;
    } else if (param > 1) {
      closest = end;
    } else {
      closest = Offset(start.dx + param * C, start.dy + param * D);
    }
    
    return (point - closest).distance;
  }

  double _getScaleFromMatrix(Matrix4 matrix) {
    // Extract scale from transformation matrix by looking at the transformation of a unit vector
    final scaleX = math.sqrt(matrix[0] * matrix[0] + matrix[1] * matrix[1]);
    final scaleY = math.sqrt(matrix[4] * matrix[4] + matrix[5] * matrix[5]);
    // Use the average of X and Y scale for uniform scaling behavior
    return (scaleX + scaleY) / 2;
  }

  void drawTransformUI(Canvas canvas, [Matrix4? viewportTransform]) {
    if (_selectedStroke == null) return;

    // Draw selection bounds
    _drawSelectionBounds(canvas, viewportTransform);
    
    // Draw transform handles
    _drawTransformHandles(canvas, viewportTransform);
  }

  void _drawSelectionBounds(Canvas canvas, [Matrix4? viewportTransform]) {
    if (_selectedStroke == null) return;

    Rect bounds;
    if (_selectedStroke is ImageStroke) {
      bounds = _getTransformedBounds(_selectedStroke as ImageStroke);
    } else if (_selectedStroke is PolylineStroke) {
      bounds = _getPolylineBounds(_selectedStroke as PolylineStroke);
    } else {
      return;
    }

    // Calculate stroke width based on zoom level
    double strokeWidth = 2.0;
    if (viewportTransform != null) {
      final scale = _getScaleFromMatrix(viewportTransform);
      strokeWidth = 2.0 / scale;
    }

    final paint = Paint()
      ..color = Colors.blue.withOpacity(0.3)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;

    canvas.drawRect(bounds, paint);
  }

  void _drawTransformHandles(Canvas canvas, [Matrix4? viewportTransform]) {
    // Calculate handle radius based on zoom level
    double handleRadius = 6.0;
    if (viewportTransform != null) {
      final scale = _getScaleFromMatrix(viewportTransform);
      handleRadius = 6.0 / scale;
    }

    final handlePaint = Paint()
      ..color = Colors.blue
      ..style = PaintingStyle.fill;

    final rotatePaint = Paint()
      ..color = Colors.green
      ..style = PaintingStyle.fill;

    final movePaint = Paint()
      ..color = Colors.orange
      ..style = PaintingStyle.fill;

    for (final handle in _handles) {
      Paint paint;
      switch (handle.mode) {
        case TransformMode.rotate:
          paint = rotatePaint;
          break;
        case TransformMode.move:
          paint = movePaint;
          break;
        default:
          paint = handlePaint;
          break;
      }

      canvas.drawCircle(handle.position, handleRadius, paint);
    }
  }
}

enum TransformMode {
  none,
  move,
  scale,
  rotate,
  scaleCorner,
}

class TransformHandle {
  final Offset position;
  final TransformMode mode;

  TransformHandle(this.position, this.mode);
}
