import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:memoria/ctx.dart';
import 'package:memoria/db/database.dart';
import 'package:memoria/utils/math.dart';
import 'package:vector_math/vector_math_64.dart' as vm;
import 'package:memoria/utils/mat4.dart';
import 'dart:math' as math;
import 'stroke.dart';

extension StrokeSelectionHelpers on BaseStroke {

  /// Draws a selection indicator around this stroke
  void drawSelfSelectionIndicator(Context ctx, Canvas canvas, { Rect? boundingBox }) {
    var rect = getUntransformedBoundingBox();
    var rect_mat = transformationMatrix;
    canvas.save();
    canvas.transform(rect_mat.storage);
    rect = rect.inflate(5);

    drawSelectionIndicator(ctx, canvas, rect);

    canvas.restore();
  }

  static void drawSelectionIndicator(Context ctx, Canvas canvas, Rect rect) {
    // canvas.save();

    // Draw dashed border effect with rounded corners
    final dashedPaint = Paint()
      ..color = Colors.blue
      ..strokeWidth = 2.0
      ..style = PaintingStyle.stroke;

    // Draw selection handles (small squares at corners)
    _drawSelectionHandles(ctx, canvas, rect);
    _drawScaleHandles(ctx, canvas, rect);
    _drawRotationHandles(ctx, canvas, rect);
    
    // Draw the selection border
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(4)),
      dashedPaint,
    );
    
    // canvas.restore();
  }

  List<Offset> getRotationHandles() {
    var rect = getUntransformedBoundingBox();
    // Calculate the rotation handle position based on the bounding box
    final topCenter = rect.topCenter;
    final handleOffset = Offset(0, -36.0 * 1); // distance above top side
    return [MathUtils.transformPoint(topCenter + handleOffset, transformationMatrix)];
  }

  List<Offset> getScaleXHandles() {
    var rect = getUntransformedBoundingBox();
    // Calculate midpoints of each side
    return [
      // Offset(rect.left + rect.width / 2, rect.top), // top center
      rect.centerRight,
      rect.centerLeft
      // Offset(rect.left + rect.width / 2, rect.bottom), // bottom center
    ].map((offset) => MathUtils.transformPoint(offset, transformationMatrix)).toList();
  }

  List<Offset> getScaleYHandles() {
    var rect = getUntransformedBoundingBox();
    // Calculate midpoints of each side
    return [
      rect.topCenter,
      rect.bottomCenter
      // Offset(rect.right, rect.top + rect.height / 2), // right center

      // Offset(rect.left, rect.top + rect.height / 2), // left center
    ].map((offset) => MathUtils.transformPoint(offset, transformationMatrix)).toList();
  }

  static void _drawRotationHandles(Context ctx, Canvas canvas, Rect rect) {
    final handlePaint = Paint()
      ..color = Colors.orange
      ..style = PaintingStyle.fill;

    final handleSize = 12.0 * ctx.scale;

    // Position the rotation handle above the top center of the rect
    final topCenter = Offset(rect.left + rect.width / 2, rect.top);
    final handleOffset = Offset(0, -36.0 * ctx.scale); // distance above top side
    final rotationHandlePos = topCenter + handleOffset;

    // Draw the rotation handle as a circle
    canvas.drawCircle(rotationHandlePos, handleSize / 2, handlePaint);
  }

  static void _drawScaleHandles(Context ctx, Canvas canvas, Rect rect) {
    final handlePaint = Paint()
      ..color = Colors.green
      ..style = PaintingStyle.fill;

    final handleSize = 12.0 * ctx.scale;

    // Calculate midpoints of each side
    final handles = [
      Offset(rect.left + rect.width / 2, rect.top), // top center
      Offset(rect.right, rect.top + rect.height / 2), // right center
      Offset(rect.left + rect.width / 2, rect.bottom), // bottom center
      Offset(rect.left, rect.top + rect.height / 2), // left center
    ];

    for (final handlePos in handles) {
      canvas.drawRect(
        Rect.fromCenter(
          center: handlePos,
          width: handleSize,
          height: handleSize,
        ),
        handlePaint,
      );
    }
  }

  /// Draws selection handles at the corners of the selection rectangle
  static void _drawSelectionHandles(Context ctx, Canvas canvas, Rect rect) {
    final handlePaint = Paint()
      ..color = Colors.blue
      ..style = PaintingStyle.fill;

    final handleSize = 12.0 * ctx.scale;
    
    // Draw handles at each corner
    final handles = [
      Offset(rect.left, rect.top),
      Offset(rect.right, rect.top),
      Offset(rect.left, rect.bottom),
      Offset(rect.right, rect.bottom),
    ];

    for (final handlePos in handles) {
      canvas.drawRect(
        Rect.fromCenter(
          center: handlePos,
          width: handleSize,
          height: handleSize,
        ),
        handlePaint,
      );
    }
  }
}