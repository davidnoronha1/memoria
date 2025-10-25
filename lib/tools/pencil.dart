import 'package:flutter/material.dart';
import 'package:memoria/ctx.dart';
import 'package:memoria/tools/tool.dart';
import 'package:memoria/strokes/polyline.dart';

class Pencil extends Tool {
  PolylineStroke? currentStroke;

  @override
  IconButton getToolButton(Context ctx) {
    return IconButton(
      icon: const Icon(Icons.edit),
      onPressed: () {
        ctx.toolbelt.selectedTool = this;
        // Pencil tool action
      },
    );
  }

  @override
  String get toolName => "Pencil";

  @override
  void drawActive(Canvas canvas, Size size, Context ctx) {
    // Draw the current stroke being drawn
    if (currentStroke != null) {
      currentStroke!.draw(canvas, size);
    }
  }

  @override
  void onPanStart(Context ctx, Offset position, CanvasOffset canvasPos) {
    // Start a new stroke using modifiers for color and width
    currentStroke = PolylineStroke(
      [canvasPos],
      ctx.toolbelt.modifiers.strokeColor,
      ctx.toolbelt.modifiers.strokeWidth,
    );
  }

  @override
  void onPanUpdate(Context ctx, Offset position, CanvasOffset canvasPos) {
    // Add point to current stroke
    if (currentStroke != null) {
      currentStroke!.points.add(canvasPos);
    }
  }

  @override
  void onPanEnd(Context ctx) {
    // Finish the stroke and add it to the context
    if (currentStroke != null) {
      ctx.strokes.finalizeAndInsertStroke(currentStroke!);
      currentStroke = null;
    }
  }
}