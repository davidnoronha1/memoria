import 'package:flutter/material.dart';
import 'package:memoria/ctx.dart';

class Tool {
  Widget getToolButton(Context ctx) {
    return IconButton(
      icon: const Icon(Icons.brush),
      onPressed: () {
        // Brush tool action
      },
    );
  }

  String name = "<UNNAMED TOOL>";

  void drawActive(Canvas canvas, Size size, Context ctx) {
    // Default implementation does nothing
  }

  void onPanStart(Context ctx, ScreenOffset position, CanvasOffset canvasPos) {}

  void onPanUpdate(Context ctx, ScreenOffset position, CanvasOffset canvasPos) {}

  void onPanEnd(Context ctx) {}
}