import 'dart:math' as math;

import 'package:flutter/material.dart' hide Matrix4;
import 'package:memoria/db/database.dart';
import 'package:vector_math/vector_math_64.dart' show Matrix4, Vector3, Quaternion;
import 'package:memoria/ctx.dart';
import 'package:memoria/strokes/stroke.dart';
import 'package:memoria/strokes/stroke_helpers.dart';
import 'package:memoria/tools/tool.dart';
import 'package:memoria/utils/mat4.dart';

enum HandleType { rotation, scaleX, scaleY, translation }

class Transform extends Tool {
  BaseStroke? selectedStroke;
  HandleType? currentOperation;
  Offset? initialCanvasPosition;
  Offset? initialScreenPosition;
  Transform();

  @override
  String get toolName => "Transform";

  @override
  IconButton getToolButton(Context ctx) {
    return IconButton(
      icon: const Icon(Icons.transform),
      onPressed: () {
        ctx.selectedTool = this;
      },
    );
  }

  @override
  void onPanStart(Context ctx, Offset position, CanvasOffset _canvasPos) {
    if (selectedStroke != null) {
      final handleHit = _getNearestHandle(ctx, _canvasPos);
      if (handleHit != null) {
        print("Handle hit: $handleHit");
        currentOperation = handleHit;
        initialCanvasPosition = _canvasPos;
        initialScreenPosition = position; // Store initial screen position for reference
        return;
      }
    }

    if (!_selectStrokes(ctx, _canvasPos)) {
      selectedStroke = null; // Clear selection if no stroke hit
      currentOperation = null; // Reset current operation
    }
  }

  double _angle(Offset p, Offset center) => math.atan2(p.dy - center.dy, p.dx - center.dx);

  @override
  void onPanUpdate(Context ctx, Offset position, CanvasOffset _canvasPos) {
    // translation
    if (currentOperation == HandleType.translation && selectedStroke != null) {
      final delta = _canvasPos - initialCanvasPosition!;
      final tmat = selectedStroke!.transformationMatrix.clone();
      
      Vector3 translation = Vector3.zero();
      Quaternion rotation = Quaternion.identity();
      Vector3 scale = Vector3.zero();
      tmat.decompose(translation, rotation, scale);
      translation += Vector3(delta.dx, delta.dy, 0.0); // Apply translation delta
      

      selectedStroke!.applyTransformationMatrix(ctx, Matrix4.compose(translation, rotation, scale));
      initialCanvasPosition = _canvasPos; // Update initial position for next update
    }

    // rotation
    if (currentOperation == HandleType.rotation && selectedStroke != null) {
      final center = selectedStroke!.getUntransformedBoundingBox().center;
      final angle = _angle(_canvasPos, center) - _angle(initialCanvasPosition!, center);
      final ntmat = selectedStroke!.transformationMatrix.clone();
      ntmat
        ..translate(center.dx, center.dy) // Translate to origin
        ..rotateZ(angle)
        ..translate(-center.dx, -center.dy); // Translate back to original position
      selectedStroke!.applyTransformationMatrix(ctx, ntmat);
      initialCanvasPosition = _canvasPos; // Update initial position for next update
    }

    // scaling
    if (currentOperation == HandleType.scaleX && selectedStroke != null) {
      final center = selectedStroke!.getUntransformedBoundingBox().center;
      final scaleX = (_canvasPos.dx - center.dx) / (initialCanvasPosition!.dx - center.dx);
      final ntmat = selectedStroke!.transformationMatrix.clone();
      ntmat
        ..translate(center.dx, center.dy) // Translate to origin
        ..scale(scaleX, 1.0) // Scale only in X direction
        ..translate(-center.dx, -center.dy); // Translate back to original position
      selectedStroke!.applyTransformationMatrix(ctx, ntmat);
      initialCanvasPosition = _canvasPos; // Update initial position for next update
    }

    if (currentOperation == HandleType.scaleY && selectedStroke != null) {
      final center = selectedStroke!.getUntransformedBoundingBox().center;
      final scaleY = (_canvasPos.dy - center.dy) / (initialCanvasPosition!.dy - center.dy);
      final ntmat = selectedStroke!.transformationMatrix.clone();
      ntmat
        ..translate(center.dx, center.dy) // Translate to origin
        ..scale(1.0, scaleY) // Scale only in Y direction
        ..translate(-center.dx, -center.dy); // Translate back to original position
      selectedStroke!.applyTransformationMatrix(ctx, ntmat);
      initialCanvasPosition = _canvasPos; // Update initial position for next update
    }
  }

  HandleType? _getNearestHandle(Context ctx, CanvasOffset canvasPos) {
    const double tolerance = 30.0;

    final rotationHandleDistances = selectedStroke!
      .getRotationHandles()
      .map((handle) => (handle - canvasPos).distance)
      .toList();
    if (rotationHandleDistances.any((d) => d < tolerance)) {
      return HandleType.rotation;
    }

    final scaleXHandleDistances = selectedStroke!
      .getScaleXHandles()
      .map((handle) => (handle - canvasPos).distance)
      .toList();
    if (scaleXHandleDistances.any((d) => d < tolerance)) {
      return HandleType.scaleX;
    }

    final scaleYHandleDistances = selectedStroke!
      .getScaleYHandles()
      .map((handle) => (handle - canvasPos).distance)
      .toList();
    if (scaleYHandleDistances.any((d) => d < tolerance)) {
      return HandleType.scaleY;
    }

    if (selectedStroke!.getVisualBoundingBox().inflate(tolerance).contains(canvasPos)) {
      return HandleType.translation;
    }

    return null;

  }

  @override
  void onPanEnd(Context ctx) {
    if (selectedStroke == null) {
      return; // No stroke selected, nothing to do
    }
    DatabaseContext.insertStrokeInTable(selectedStroke!);
  }

  bool _selectStrokes(Context ctx, CanvasOffset canvasPos) {
    // selectedStrokes.clear();
    bool hitStroke = false;
    for (var stroke in ctx.strokes) {
      if (stroke.getVisualBoundingBox().inflate(5).contains(canvasPos)) {
        // print("Selected stroke: ${stroke.runtimeType}");
        selectedStroke = stroke;
        hitStroke = true;
        break;
      }
    }
    return hitStroke;
  }

  @override
  void drawActive(Canvas canvas, Size size, Context ctx) {
    if (null != selectedStroke) {
      selectedStroke!.drawSelfSelectionIndicator(ctx, canvas);
    }
  }
}
