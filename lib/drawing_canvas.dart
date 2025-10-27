import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_resizable_container/flutter_resizable_container.dart';
import 'package:memoria/ui/appbar.dart';
import 'package:memoria/ui/rendercanvas.dart';
import 'package:memoria/ctx.dart';
import 'package:memoria/ui/interaction_handler.dart';
import 'package:memoria/ui/pdf_panel.dart';

class DrawingCanvas extends StatefulWidget {
  final Context ctx = Context();
  DrawingCanvas({super.key});

  @override
  State<DrawingCanvas> createState() => _DrawingCanvasState(ctx);
}

class _DrawingCanvasState extends State<DrawingCanvas> {
  final Context ctx;
  Timer? _autoSaveTimer;
  bool _showPdfPanel = false;

  _DrawingCanvasState(this.ctx) {
    // ctx.strokes.forScaffoldUpdate = () {
    //   setState(() {});
    // };
  }

  @override
  void dispose() {
    _autoSaveTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: MemoriaAppBar(
        ctx: ctx,
        onTogglePdfPanel: () {
          setState(() {
            _showPdfPanel = !_showPdfPanel;
          });
        },
      ),
      body: ResizableContainer(
        direction: Axis.horizontal,
        children: [
          ResizableChild(
            child: InteractionHandler(
                ctx: ctx,
                onUpdate: () => {},
                onPdfDropped: (assetId) => {
                  ctx.pdfViewer?.loadPDF(assetId),
                },
                child: RenderCanvas(
                  ctx: ctx,
                  children: ctx.strokes.widgetStrokeWidgets,
                ),
              ),
          ),
          // if (_showPdfPanel) ...[
            ResizableChild(
              size: (_showPdfPanel || (ctx.loadedPDFAssetId != -1)) ? ResizableSize.expand() : ResizableSize.pixels(0),
              divider: ResizableDivider(thickness: 8, padding: 8),
              child: PDFViewer(ctx: ctx),
            ),
          ],
        // ],
      ),
    );
  }
}
