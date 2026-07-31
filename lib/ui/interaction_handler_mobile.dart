import 'dart:ui';

import 'package:desktop_drop/desktop_drop.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:cross_file/cross_file.dart';
import 'package:flutter/services.dart';
import 'package:memoria/db/database.dart';
import 'package:memoria/strokes/image.dart';
import 'package:memoria/ui/cursor_position_overlay.dart';
import 'package:memoria/ui/interaction_handler.dart';

class InteractionHandlerMobileState extends State<InteractionHandler> {
  final FocusNode _focusNode = FocusNode();
  bool _isDragging = false;
  final bool _isRightClickPanning = false;

  Offset? _mousePosition;

  // --- Touch gesture tracking ---
  final Map<int, Offset> _touchPoints = {};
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
                      widget.ctx.toolbelt.selectedTool.onPanStart(
                        widget.ctx,
                        details.localPosition,
                        widget.ctx.toCanvas(details.localPosition),
                      );
                      widget.onUpdate();
                    }
                  },
                  onPanUpdate: (details) {
                    widget.ctx.toolbelt.selectedTool.onPanUpdate(
                      widget.ctx,
                      details.localPosition,
                      widget.ctx.toCanvas(details.localPosition),
                    );
                    widget.onUpdate();
                  },
                  onPanEnd: (s) {
                    widget.ctx.toolbelt.selectedTool.onPanEnd(widget.ctx);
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
