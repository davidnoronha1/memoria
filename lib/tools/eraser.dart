import 'package:flutter/material.dart';
import 'package:memoria/ctx.dart';
import 'package:memoria/tools/tool.dart';
import 'package:memoria/strokes/polyline.dart';
import 'package:memoria/strokes/stroke.dart';

class Eraser extends Tool  {
  List<Offset> eraserPath = [];

  @override
  IconButton getToolButton(Context ctx) {
    return IconButton(
      icon: const Icon(Icons.auto_fix_off),
      onPressed: () {
        ctx.selectedTool = this;
      },
    );
  }

  @override
  String get toolName => "Eraser";

  @override
  void drawActive(Canvas canvas, Size size, Context ctx) {
    // Draw the eraser preview circle using stroke width from modifiers
    if (eraserPath.isNotEmpty) {
      final paint = Paint()
        ..color = Colors.red.withOpacity(0.3)
        ..style = PaintingStyle.fill;
      
      // Use stroke width from modifiers as eraser radius (with multiplier for visibility)
      final eraserRadius = ctx.modifiers.strokeWidth * 2.5;
      canvas.drawCircle(eraserPath.last, eraserRadius, paint);
    }
  }

  @override
  void onPanStart(Context ctx, Offset position, CanvasOffset _canvasPos) {
    eraserPath.clear();
    eraserPath.add(_canvasPos);
    _eraseAtPosition(ctx, _canvasPos);
  }

  @override
  void onPanUpdate(Context ctx, Offset position, CanvasOffset _canvasPos) {
    eraserPath.add(_canvasPos);
    _eraseAtPosition(ctx, _canvasPos);
  }

  @override
  void onPanEnd(Context ctx) {
    eraserPath.clear();
  }

  void _eraseAtPosition(Context ctx, Offset position) {
    ctx.strokes.removeWhere((stroke) => _strokeIntersectsEraser(ctx, stroke, position));
  }

  bool _strokeIntersectsEraser(Context ctx, BaseStroke stroke, Offset eraserPosition) {
    // if (stroke is Polyline) {
    //   // Use the stroke width from modifiers as the eraser radius
    //   final eraserRadius = ctx.modifiers.strokeWidth * 2.5; // Make eraser slightly larger than stroke
    //   return stroke.containsPoint(eraserPosition, tolerance: eraserRadius);
    // }
    // For other stroke types, use the base containsPoint method
    return stroke.containsPoint(eraserPosition);
  }
}
