import 'dart:async';
import 'package:flutter/material.dart';
import 'package:memoria/app/appbar.dart';
import 'package:memoria/app/rendercanvas.dart';
import 'package:memoria/ctx.dart';
import 'package:memoria/app/interaction_handler.dart';
import 'package:memoria/db/database.dart';

class DrawingCanvas extends StatefulWidget {
  final Context ctx = Context();
  DrawingCanvas({Key? key}) : super(key: key);

  @override
  State<DrawingCanvas> createState() => _DrawingCanvasState(ctx);
}

class _DrawingCanvasState extends State<DrawingCanvas> {
  final Context ctx;
  Timer? _autoSaveTimer;

  _DrawingCanvasState(this.ctx) {
    ctx.forScaffoldUpdate = () {
      setState(() {});
    };
  }



  @override
  void dispose() {
    _autoSaveTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: MemoriaAppBar(ctx: ctx),
      body: InteractionHandler(
        ctx: ctx,
        onUpdate: () => setState(() {}),
        child: RenderCanvas(ctx: ctx, children: ctx.getWidgetStrokeWidgets())
      ),
    );
  }
}
