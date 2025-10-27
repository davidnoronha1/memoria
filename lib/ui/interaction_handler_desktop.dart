import 'dart:async';
import 'dart:convert';
import 'dart:ui';
import 'dart:ui' as ui;

import 'package:desktop_drop/desktop_drop.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:cross_file/cross_file.dart';
import 'package:flutter/services.dart';
import 'package:memoria/db/database.dart';
import 'package:memoria/strokes/group_stroke.dart';
import 'package:memoria/strokes/image.dart';
import 'package:memoria/tools/transform.dart';
import 'package:memoria/ui/cursor_position_overlay.dart';
import 'package:memoria/ui/interaction_handler.dart';
import 'package:super_clipboard/super_clipboard.dart';

class InteractionHandlerDesktopState extends State<InteractionHandler> {
  final FocusNode _focusNode = FocusNode();
  bool _isDragging = false;
  bool _isRightClickPanning = false;

  Offset? _mousePosition;

  @override
  void initState() {
    super.initState();
    RawKeyboard.instance.addListener(_handleKey);
  }

  @override
  void dispose() {
    RawKeyboard.instance.removeListener(_handleKey);
    _focusNode.dispose();
    super.dispose();
  }

  void _handleKey(RawKeyEvent event) async {
    if (event is RawKeyDownEvent &&
        event.isControlPressed &&
        event.logicalKey == LogicalKeyboardKey.keyC) {
      debugPrint('Copy attempted');
      final ctx = widget.ctx;
      if (ctx.toolbelt.selectedTool is TransformTool &&
          (ctx.toolbelt.selectedTool as TransformTool).selectedStroke is SelectionStroke) {
        final groupStroke =
            (ctx.toolbelt.selectedTool as TransformTool).selectedStroke as SelectionStroke;


        ctx.strokes.lockedStrokes.clear(); // Clear any previous locks
        groupStroke.lock();

        final data = DataWriterItem();
        data.add(Formats.png(await groupStroke.getAsImage(ctx)));
        data.add(Formats.json(await groupStroke.getAsCopyData(ctx)));

        await SystemClipboard.instance?.write([data]);
        print('Copied group stroke as image to clipboard');
      }
    } else if (event is RawKeyDownEvent &&
        event.isControlPressed &&
        event.logicalKey == LogicalKeyboardKey.keyV) {
      debugPrint('Paste attempted');
      final ctx = widget.ctx;
      final reader = await SystemClipboard.instance?.read();
      if (reader != null) {
        if (reader.canProvide(Formats.json)) {
          final completer = Completer<DataReaderFile>();
          reader.getFile(Formats.json, completer.complete);
          final dataFile = await completer.future;
          final jsonData = await dataFile
              .readAll()
              .then((value) => utf8.decode(value))
              .then((value) => json.decode(value));
          print(jsonData);
          if (jsonData is Map<String, dynamic> &&
              jsonData['data_type'] == 'group_stroke_copy') {

              if (_mousePosition == null) {
                print("did not get mouse position");
              }

            final canvasOffset = ctx.toCanvas(_mousePosition ?? Offset.zero);

            // final groupStroke =
            await SelectionStroke.fromCopyData(ctx, jsonData, canvasOffset);
            // ctx.finalizeAndInsertStroke(groupStroke);
            print('Pasted group stroke from clipboard at $canvasOffset');
          }
        } else {
          print('Clipboard does not contain JSON data');
        }
      }
    }
  }

  Offset get offset => widget.ctx.offset;
  double get scale => widget.ctx.scale;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onHover: (PointerHoverEvent event) {
        setState(() {
          _mousePosition = event.localPosition;
        });
      },
      child: Focus(
        focusNode: _focusNode,
        autofocus: true,
        child: DropTarget(
          onDragDone: _handleFileDrop,
          onDragEntered: (_) => setState(() => _isDragging = true),
          onDragExited: (_) => setState(() => _isDragging = false),
          child: Stack(
            children: [
              Listener(
                onPointerSignal: (event) {
                  if (event is PointerScrollEvent) _handleZoom(event);
                },
                onPointerDown: (event) {
                  if (event.kind == PointerDeviceKind.mouse &&
                      event.buttons == kSecondaryMouseButton) {
                    _isRightClickPanning = true;
                  }
                },
                onPointerUp: (event) {
                  if (event.kind == PointerDeviceKind.mouse) {
                    _isRightClickPanning = false;
                    widget.ctx.onViewportChanged();
                  }
                },
                onPointerMove: (event) {
                  if (_isRightClickPanning) {
                    setState(() {
                      widget.ctx.offset += event.delta;
                    });
                    widget.onUpdate();
                  }
                },
                child: GestureDetector(
                  onPanStart: (details) {
                    if (!_isRightClickPanning) {
                      widget.ctx.toolbelt.selectedTool.onPanStart(
                          widget.ctx,
                          details.localPosition,
                          widget.ctx.toCanvas(details.localPosition));
                      widget.onUpdate();
                    }
                  },
                  onPanUpdate: (details) {
                    if (!_isRightClickPanning) {
                      widget.ctx.toolbelt.selectedTool.onPanUpdate(
                          widget.ctx,
                          details.localPosition,
                          widget.ctx.toCanvas(details.localPosition));
                      widget.onUpdate();
                    }
                  },
                  onPanEnd: (_) {
                    if (!_isRightClickPanning) {
                      widget.ctx.toolbelt.selectedTool.onPanEnd(widget.ctx);
                      widget.onUpdate();
                    }
                  },
                  child: Container(
                    width: double.infinity,
                    height: double.infinity,
                    decoration: _isDragging
                        ? BoxDecoration(
                            border: Border.all(color: Colors.blue, width: 2),
                            color: Colors.blue.withOpacity(0.1),
                          )
                        : null,
                    child: widget.child,
                  ),
                ),
              ),
              // Cursor position overlay
              // CursorPositionOverlay(
              //   ctx: widget.ctx,
              //   screenPosition: _mousePosition,
              // ),
            ],
          ),
        ),
      ),
    );
  }

  void _handleZoom(PointerScrollEvent event) {
    const zoomFactor = 1.1;
    final mousePos = event.localPosition;
    final delta = event.scrollDelta.dy;
    final zoomIn = delta < 0;
    final scaleChange = zoomIn ? zoomFactor : (1 / zoomFactor);

    final focalCanvas = (mousePos - widget.ctx.offset) / widget.ctx.scale;

    setState(() {
      widget.ctx.scale *= scaleChange;
      widget.ctx.offset = mousePos - focalCanvas * widget.ctx.scale;
    });
    widget.ctx.onViewportChanged();
    widget.onUpdate();
  }

  Future<void> _handleFileDrop(DropDoneDetails detail) async {
    for (final file in detail.files) {
      if (_isImageFile(file.path)) {
        await _createImageStroke(
            widget.ctx.toCanvas(detail.localPosition), file);
      } else if (_isPdfFile(file.path)) {
        await _handlePdfDrop(file);
      }
    }
    setState(() => _isDragging = false);
    widget.onUpdate();
  }

  bool _isImageFile(String path) {
    final ext = path.toLowerCase().split('.').last;
    return ['png', 'jpg', 'jpeg', 'gif', 'bmp', 'webp'].contains(ext);
  }

  bool _isPdfFile(String path) {
    final ext = path.toLowerCase().split('.').last;
    return ext == 'pdf';
  }

  Future<void> _handlePdfDrop(XFile file) async {
    try {
      final bytes = await file.readAsBytes();
      final filename = file.name;

      final assetId = await DatabaseContext.insertAsset(
          'PDF', 'application/pdf', filename, bytes);
      widget.onPdfDropped?.call(assetId);

      print(
          'PDF saved with asset ID: $assetId, filename: $filename (${bytes.length} bytes)');
    } catch (e) {
      print('Error handling PDF drop: $e');
    }
  }

  Future<void> _createImageStroke(Offset position, XFile file) async {
    try {
      final bytes = await file.readAsBytes();
      final codec = await ui.instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();
      final image = frame.image;

      final imageStroke = ImageStroke(image, topLeft: position);
      widget.ctx.strokes.finalizeAndInsertStroke(imageStroke);
    } catch (e) {
      print('Error loading image: $e');
    }
  }
}

