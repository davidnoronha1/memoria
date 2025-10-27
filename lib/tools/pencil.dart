import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:memoria/ctx.dart';
import 'package:memoria/tools/tool.dart';
import 'package:memoria/strokes/polyline.dart';

class Pencil extends Tool {
  PolylineStroke? currentStroke;
  List<double> currentPoints = [];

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
    currentPoints = [canvasPos.dx, canvasPos.dy];
    currentStroke = PolylineStroke(
      Float32List.fromList([canvasPos.dx, canvasPos.dy]),
      ctx.toolbelt.modifiers.strokeColor,
      ctx.toolbelt.modifiers.strokeWidth,
    );
  }

  @override
  void onPanUpdate(Context ctx, Offset position, CanvasOffset canvasPos) {
    // Add point to current stroke
    if (currentStroke != null) {
      currentPoints.addAll([canvasPos.dx, canvasPos.dy]);
      currentStroke!.points = Float32List.fromList(currentPoints);
    }
  }

  @override
  void onPanEnd(Context ctx) {
    // Finish the stroke and add it to the context
    if (currentStroke != null) {
      ctx.strokes.finalizeAndInsertStroke(currentStroke!);
      currentStroke = null;
      currentPoints = [];
    }
  }
}