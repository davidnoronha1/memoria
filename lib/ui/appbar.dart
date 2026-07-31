
import 'package:flutter/material.dart';
import 'package:memoria/ctx.dart';

class MemoriaAppBar extends AppBar {
  final Context ctx;
  final VoidCallback? onTogglePdfPanel;

  MemoriaAppBar({
    super.key, 
    required this.ctx,
    this.onTogglePdfPanel,
  }) : super(
    title: const Text('Drawing Canvas'),
    actions: [
      ...ctx.toolbelt.tools.map((tool) => tool.getToolButton(ctx)),
      ctx.toolbelt.modifiers.strokeWidthDropdown(),
      ctx.toolbelt.modifiers.colorDropdown(),
      IconButton(
        icon: const Icon(Icons.undo),
        onPressed: ctx.undo,
        tooltip: 'Undo',
      ),
      IconButton(
        icon: const Icon(Icons.arrow_outward),
        onPressed: ctx.redo,
        tooltip: 'Create Nested Canvas'
      ),
      IconButton(
        icon: const Icon(Icons.redo),
        onPressed: ctx.redo,
        tooltip: 'Redo',
      ),
      if (onTogglePdfPanel != null)
        IconButton(
          icon: const Icon(Icons.picture_as_pdf),
          onPressed: onTogglePdfPanel,
          tooltip: 'Toggle PDF Panel',
        ),
    ],
  );
}
