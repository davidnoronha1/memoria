import 'dart:math' as math;

import 'package:flutter/material.dart' hide Matrix4;
import 'package:vector_math/vector_math_64.dart' show Matrix4, Vector3, Quaternion;
import 'package:memoria/ctx.dart';
import 'package:memoria/strokes/stroke.dart';
import 'package:memoria/strokes/helpers/stroke_transform_helpers.dart';
import 'package:memoria/tools/tool.dart';

enum HandleType { rotation, scaleX, scaleY, translation }

class TransformTool extends Tool {
  BaseStroke? selectedStroke;
  HandleType? currentOperation;
  Offset? initialCanvasPosition;
  Offset? initialScreenPosition;
  Vector3? _localGrabPoint; // stores local grab point for translation

  TransformTool();

  @override
  String get toolName => "Transform";

  @override
  IconButton getToolButton(Context ctx) {
    return IconButton(
      icon: const Icon(Icons.transform),
      onPressed: () {
        ctx.toolbelt.selectedTool = this;
      },
    );
  }

  double _angle(Offset p, Offset center) =>
      math.atan2(p.dy - center.dy, p.dx - center.dx);

  @override
  void onPanStart(Context ctx, Offset position, CanvasOffset canvasPos) {
    if (selectedStroke != null) {
      final handleHit = _getNearestHandle(ctx, canvasPos);
      if (handleHit != null) {
        currentOperation = handleHit;
        initialCanvasPosition = canvasPos;
        initialScreenPosition = position;

        // compute local grab point for translation
        if (handleHit == HandleType.translation) {
          final inv = selectedStroke!.transformationMatrix.clone();
          inv.invert();
          final local = inv.transform3(Vector3(canvasPos.dx, canvasPos.dy, 0.0));
          _localGrabPoint = local;
        } else {
          _localGrabPoint = null;
        }
        return;
      }
    }

    // Try selecting stroke
    if (!_selectStrokes(ctx, canvasPos)) {
      selectedStroke = null;
      currentOperation = null;
      _localGrabPoint = null;
    }
  }

  @override
  void onPanUpdate(Context ctx, Offset position, CanvasOffset canvasPos) {
    if (selectedStroke == null) return;

    // === TRANSLATION ===
    if (currentOperation == HandleType.translation) {
      final tmat = selectedStroke!.transformationMatrix.clone();

      Vector3 translation = Vector3.zero();
      Quaternion rotation = Quaternion.identity();
      Vector3 scale = Vector3.zero();
      tmat.decompose(translation, rotation, scale);

      if (_localGrabPoint == null) {
        // fallback: simple delta-based translation
        final delta = canvasPos - initialCanvasPosition!;
        final newTranslation =
            translation + Vector3(delta.dx, delta.dy, 0.0);
        selectedStroke!
            .applyTransformationMatrix(ctx, Matrix4.compose(newTranslation, rotation, scale));
        initialCanvasPosition = canvasPos;
        return;
      }

      // proper: maintain grabbed point under cursor
      final rsMat = Matrix4.compose(Vector3.zero(), rotation, scale);
      final worldOfLocal = rsMat.transform3(_localGrabPoint!);
      final desiredTranslation =
          Vector3(canvasPos.dx, canvasPos.dy, 0.0) - worldOfLocal;

      selectedStroke!.applyTransformationMatrix(
        ctx,
        Matrix4.compose(desiredTranslation, rotation, scale),
      );
      initialCanvasPosition = canvasPos;
      return;
    }

    // === ROTATION ===
    if (currentOperation == HandleType.rotation) {
      final center = selectedStroke!.untransformedBoundingBox.center;
      final angle =
          _angle(canvasPos, center) - _angle(initialCanvasPosition!, center);

      final ntmat = selectedStroke!.transformationMatrix.clone()
        ..translate(center.dx, center.dy)
        ..rotateZ(angle)
        ..translate(-center.dx, -center.dy);

      selectedStroke!.applyTransformationMatrix(ctx, ntmat);
      initialCanvasPosition = canvasPos;
      return;
    }

    // === SCALE X ===
    if (currentOperation == HandleType.scaleX) {
      final center = selectedStroke!.untransformedBoundingBox.center;
      final scaleX =
          (canvasPos.dx - center.dx) / (initialCanvasPosition!.dx - center.dx);

      final ntmat = selectedStroke!.transformationMatrix.clone()
        ..translate(center.dx, center.dy)
        ..scale(scaleX, 1.0)
        ..translate(-center.dx, -center.dy);

      selectedStroke!.applyTransformationMatrix(ctx, ntmat);
      initialCanvasPosition = canvasPos;
      return;
    }

    // === SCALE Y ===
    if (currentOperation == HandleType.scaleY) {
      final center = selectedStroke!.untransformedBoundingBox.center;
      final scaleY =
          (canvasPos.dy - center.dy) / (initialCanvasPosition!.dy - center.dy);

      final ntmat = selectedStroke!.transformationMatrix.clone()
        ..translate(center.dx, center.dy)
        ..scale(1.0, scaleY)
        ..translate(-center.dx, -center.dy);

      selectedStroke!.applyTransformationMatrix(ctx, ntmat);
      initialCanvasPosition = canvasPos;
      return;
    }
  }

  @override
  void onPanEnd(Context ctx) {
    selectedStroke?.finalizeStroke();
    currentOperation = null;
    _localGrabPoint = null;
  }

  HandleType? _getNearestHandle(Context ctx, CanvasOffset canvasPos) {
    const double tolerance = 30.0;

    final rotationHandles = selectedStroke!.getRotationHandles();
    if (rotationHandles.any((h) => (h - canvasPos).distance < tolerance)) {
      return HandleType.rotation;
    }

    final scaleXHandles = selectedStroke!.getScaleXHandles();
    if (scaleXHandles.any((h) => (h - canvasPos).distance < tolerance)) {
      return HandleType.scaleX;
    }

    final scaleYHandles = selectedStroke!.getScaleYHandles();
    if (scaleYHandles.any((h) => (h - canvasPos).distance < tolerance)) {
      return HandleType.scaleY;
    }

    if (selectedStroke!
        .containsPointForSelection(canvasPos, tolerance: tolerance)) {
      return HandleType.translation;
    }

    return null;
  }

  bool _selectStrokes(Context ctx, CanvasOffset canvasPos) {
    for (var stroke in ctx.strokes.allStrokes) {
      if (stroke.containsPointForSelection(canvasPos, tolerance: 5.0)) {
        selectedStroke = stroke;
        return true;
      }
    }
    return false;
  }

  @override
  void drawActive(Canvas canvas, Size size, Context ctx) {
    selectedStroke?.drawSelfSelectionIndicator(ctx, canvas);
  }
}
