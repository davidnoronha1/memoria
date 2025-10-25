// interaction_handler.dart
import 'dart:async';
import 'dart:convert' show utf8, json;
import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:desktop_drop/desktop_drop.dart';
import 'package:memoria/strokes/group_stroke.dart';
import 'dart:ui' as ui;
import 'package:cross_file/cross_file.dart';
import 'package:memoria/strokes/image.dart';
import 'package:super_clipboard/super_clipboard.dart';
import 'package:memoria/ctx.dart';
import 'package:memoria/db/database.dart';
import 'package:memoria/tools/transform.dart';
import 'package:memoria/app/cursor_position_overlay.dart';

class InteractionHandler extends StatefulWidget {
  final Widget child;
  final Context ctx;
  final VoidCallback onUpdate;
  final Function(int assetId)? onPdfDropped;

  const InteractionHandler({
    super.key,
    required this.child,
    required this.ctx,
    required this.onUpdate,
    this.onPdfDropped,
  });

  @override
  State<InteractionHandler> createState() {
    if (Platform.isLinux || Platform.isWindows || Platform.isMacOS) {
      return _InteractionHandlerDesktopState();
    }
    else {
      return _InteractionHandlerMobileState();
    }
  }
}


class _InteractionHandlerDesktopState extends State<InteractionHandler> {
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
      if (ctx.selectedTool is TransformTool &&
          (ctx.selectedTool as TransformTool).selectedStroke is SelectionStroke) {
        final groupStroke =
            (ctx.selectedTool as TransformTool).selectedStroke as SelectionStroke;


        ctx.lockedStrokes.clear(); // Clear any previous locks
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
                      widget.ctx.selectedTool.onPanStart(
                          widget.ctx,
                          details.localPosition,
                          widget.ctx.toCanvas(details.localPosition));
                      widget.onUpdate();
                    }
                  },
                  onPanUpdate: (details) {
                    if (!_isRightClickPanning) {
                      widget.ctx.selectedTool.onPanUpdate(
                          widget.ctx,
                          details.localPosition,
                          widget.ctx.toCanvas(details.localPosition));
                      widget.onUpdate();
                    }
                  },
                  onPanEnd: (_) {
                    if (!_isRightClickPanning) {
                      widget.ctx.selectedTool.onPanEnd(widget.ctx);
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
              CursorPositionOverlay(
                ctx: widget.ctx,
                screenPosition: _mousePosition,
              ),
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

      final imageStroke = ImageStroke(topLeft: position, image: image);
      widget.ctx.finalizeAndInsertStroke(imageStroke);
    } catch (e) {
      print('Error loading image: $e');
    }
  }
}

class _InteractionHandlerMobileState extends State<InteractionHandler> {
  final FocusNode _focusNode = FocusNode();
  bool _isDragging = false;
  bool _isRightClickPanning = false;

  Offset? _mousePosition;

  // --- Touch gesture tracking ---
  Map<int, Offset> _touchPoints = {};
  double? _initialScale;
  Offset? _initialOffset;
  double? _initialDistance;
  Offset? _initialFocalPoint;

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  Offset get offset => widget.ctx.offset;
  double get scale => widget.ctx.scale;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onHover: (PointerHoverEvent event) {
        setState(() => _mousePosition = event.localPosition);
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
                onPointerDown: (event) {
                  if (event.kind == PointerDeviceKind.touch) {
                    _touchPoints[event.pointer] = event.localPosition;
                    if (_touchPoints.length == 2) {
                      _initializeTwoFingerGesture();
                    }
                  }
                },
                onPointerMove: (event) {
                  if (event.kind != PointerDeviceKind.touch) return;
                  if (_touchPoints.containsKey(event.pointer)) {
                    _touchPoints[event.pointer] = event.localPosition;
                  }

                  if (_touchPoints.length == 2) {
                    _handleTwoFingerPanZoom();
                  } else if (_isRightClickPanning) {
                    // single finger panning if you want
                    setState(() => widget.ctx.offset += event.delta);
                    widget.onUpdate();
                  }
                },
                onPointerUp: (event) {
                  _touchPoints.remove(event.pointer);
                  if (_touchPoints.length < 2) {
                    _initialScale = null;
                    _initialDistance = null;
                    _initialFocalPoint = null;
                  }
                },
                onPointerCancel: (event) {
                  _touchPoints.clear();
                  _initialScale = null;
                  _initialDistance = null;
                  _initialFocalPoint = null;
                },
                onPointerSignal: (event) {
                  if (event is PointerScrollEvent) {
                    _handleDesktopZoom(event);
                  }
                },
                child: GestureDetector(
                  onPanStart: (details) {
                    if (details.kind == PointerDeviceKind.stylus) {
                      widget.ctx.selectedTool.onPanStart(
                        widget.ctx,
                        details.localPosition,
                        widget.ctx.toCanvas(details.localPosition),
                      );
                      widget.onUpdate();
                    }
                  },
                  onPanUpdate: (details) {
                    widget.ctx.selectedTool.onPanUpdate(
                      widget.ctx,
                      details.localPosition,
                      widget.ctx.toCanvas(details.localPosition),
                    );
                    widget.onUpdate();
                  },
                  onPanEnd: (s) {
                    widget.ctx.selectedTool.onPanEnd(widget.ctx);
                    widget.onUpdate();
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
              CursorPositionOverlay(
                ctx: widget.ctx,
                screenPosition: _mousePosition,
              ),
            ],
          ),
        ),
      ),
    );
  }

  // --- Touch Gesture Helpers ---
  void _initializeTwoFingerGesture() {
    final points = _touchPoints.values.toList();
    if (points.length < 2) return;
    _initialDistance = (points[0] - points[1]).distance;
    _initialFocalPoint = (points[0] + points[1]) / 2.0;
    _initialScale = widget.ctx.scale;
    _initialOffset = widget.ctx.offset;
  }

  void _handleTwoFingerPanZoom() {
    final points = _touchPoints.values.toList();
    if (points.length < 2 || _initialDistance == null) return;

    final newDistance = (points[0] - points[1]).distance;
    final newFocal = (points[0] + points[1]) / 2.0;

    final scaleChange = newDistance / _initialDistance!;
    final newScale = (_initialScale ?? widget.ctx.scale) * scaleChange;

    final focalCanvas = (_initialFocalPoint! - _initialOffset!) / _initialScale!;
    final newOffset = newFocal - focalCanvas * newScale;

    setState(() {
      widget.ctx.scale = newScale;
      widget.ctx.offset = newOffset;
    });
    widget.ctx.onViewportChanged();
    widget.onUpdate();
  }

  void _handleDesktopZoom(PointerScrollEvent event) {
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

  // --- File Handling ---
  Future<void> _handleFileDrop(DropDoneDetails detail) async {
    for (final file in detail.files) {
      if (_isImageFile(file.path)) {
        await ImageStroke.createImageStroke(widget.ctx, widget.ctx.toCanvas(detail.localPosition), file);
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

  bool _isPdfFile(String path) => path.toLowerCase().endsWith('.pdf');

  Future<void> _handlePdfDrop(XFile file) async {
    try {
      final bytes = await file.readAsBytes();
      final filename = file.name;
      final assetId = await DatabaseContext.insertAsset(
          'PDF', 'application/pdf', filename, bytes);
      widget.onPdfDropped?.call(assetId);
    } catch (e) {
      print('Error handling PDF drop: $e');
    }
  }


}
