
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
      ...ctx.toolsList.map((tool) => tool.getToolButton(ctx)),
      ctx.modifiers.strokeWidthDropdown(),
      ctx.modifiers.colorDropdown(),
      if (onTogglePdfPanel != null)
        IconButton(
          icon: const Icon(Icons.picture_as_pdf),
          onPressed: onTogglePdfPanel,
          tooltip: 'Toggle PDF Panel',
        ),
    ],
  );
}
