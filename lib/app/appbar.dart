
import 'package:flutter/material.dart';
import 'package:memoria/ctx.dart';

class MemoriaAppBar extends AppBar {
  final Context ctx;

  MemoriaAppBar({Key? key, required this.ctx}) : super(
    key: key,
    title: Text('Drawing Canvas'),
    actions: [
      ...ctx.toolsList.map((tool) => tool.getToolButton(ctx)),
      ctx.modifiers.strokeWidthDropdown(),
      ctx.modifiers.colorDropdown(),
    ],
  );
}
