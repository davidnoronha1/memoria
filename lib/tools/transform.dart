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
  void onPanStart(Context ctx, Offset position, CanvasOffset canvasPos) {
    if (selectedStroke != null) {
      final handleHit = _getNearestHandle(ctx, canvasPos);
      if (handleHit != null) {
        print("Handle hit: $handleHit");
        currentOperation = handleHit;
        initialCanvasPosition = canvasPos;
        initialScreenPosition = position; // Store initial screen position for reference
        return;
      }
    }

    if (!_selectStrokes(ctx, canvasPos)) {
      selectedStroke = null; // Clear selection if no stroke hit
      currentOperation = null; // Reset current operation
    }
  }

  double _angle(Offset p, Offset center) => math.atan2(p.dy - center.dy, p.dx - center.dx);

  @override
  void onPanUpdate(Context ctx, Offset position, CanvasOffset canvasPos) {
    // translation
    if (currentOperation == HandleType.translation && selectedStroke != null) {
      final delta = canvasPos - initialCanvasPosition!;
      final tmat = selectedStroke!.transformationMatrix.clone();
      
      Vector3 translation = Vector3.zero();
      Quaternion rotation = Quaternion.identity();
      Vector3 scale = Vector3.zero();
      tmat.decompose(translation, rotation, scale);
      translation += Vector3(delta.dx, delta.dy, 0.0); // Apply translation delta

      selectedStroke!.applyTransformationMatrix(ctx, Matrix4.compose(translation, rotation, scale));
      initialCanvasPosition = canvasPos; // Update initial position for next update
    }

    // rotation
    if (currentOperation == HandleType.rotation && selectedStroke != null) {
      final center = selectedStroke!.untransformedBoundingBox.center;
      final angle = _angle(canvasPos, center) - _angle(initialCanvasPosition!, center);
      final ntmat = selectedStroke!.transformationMatrix.clone();
      ntmat
        ..translate(center.dx, center.dy) // Translate to origin
        ..rotateZ(angle)
        ..translate(-center.dx, -center.dy); // Translate back to original position
      selectedStroke!.applyTransformationMatrix(ctx, ntmat);
      initialCanvasPosition = canvasPos; // Update initial position for next update
    }

    // scaling
    if (currentOperation == HandleType.scaleX && selectedStroke != null) {
      final center = selectedStroke!.untransformedBoundingBox.center;
      final scaleX = (canvasPos.dx - center.dx) / (initialCanvasPosition!.dx - center.dx);
      final ntmat = selectedStroke!.transformationMatrix.clone();
      ntmat
        ..translate(center.dx, center.dy) // Translate to origin
        ..scale(scaleX, 1.0) // Scale only in X direction
        ..translate(-center.dx, -center.dy); // Translate back to original position
      selectedStroke!.applyTransformationMatrix(ctx, ntmat);
      initialCanvasPosition = canvasPos; // Update initial position for next update
    }

    if (currentOperation == HandleType.scaleY && selectedStroke != null) {
      final center = selectedStroke!.untransformedBoundingBox.center;
      final scaleY = (canvasPos.dy - center.dy) / (initialCanvasPosition!.dy - center.dy);
      final ntmat = selectedStroke!.transformationMatrix.clone();
      ntmat
        ..translate(center.dx, center.dy) // Translate to origin
        ..scale(1.0, scaleY) // Scale only in Y direction
        ..translate(-center.dx, -center.dy); // Translate back to original position
      selectedStroke!.applyTransformationMatrix(ctx, ntmat);
      initialCanvasPosition = canvasPos; // Update initial position for next update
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

    if (selectedStroke!.containsPoint(canvasPos, tolerance: tolerance)) {
      return HandleType.translation;
    }

    return null;

  }

  @override
  void onPanEnd(Context ctx) {
    if (selectedStroke == null || selectedStroke!.isTransient == true) {
      return; // No stroke selected, nothing to do
    }
    DatabaseContext.insertStrokeInTable(selectedStroke!);
  }

  bool _selectStrokes(Context ctx, CanvasOffset canvasPos) {
    // selectedStrokes.clear();
    bool hitStroke = false;
    for (var stroke in ctx.strokes) {
      if (stroke.containsPoint(canvasPos, tolerance: 5.0)) {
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
