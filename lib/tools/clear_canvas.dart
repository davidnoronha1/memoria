import 'package:flutter/material.dart';
import 'package:memoria/ctx.dart';

import 'tool.dart';
class ClearTool extends Tool {
  @override
  IconButton getToolButton(Context ctx) {
    return IconButton(
      icon: const Icon(Icons.clear),
      onPressed: () {
        ctx.strokes.clear();
      },
    );
  }

  @override
  String get toolName => "Clear Canvas";
}