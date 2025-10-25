import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:memoria/ctx.dart';

class CursorPositionOverlay extends StatelessWidget {
  final Context ctx;
  final Offset? screenPosition;
  final Offset? canvasPosition;

  const CursorPositionOverlay({
    super.key,
    required this.ctx,
    this.screenPosition,
    this.canvasPosition,
  });

  @override
  Widget build(BuildContext context) {
    if (screenPosition == null) {
      return const SizedBox.shrink();
    }

    final computedCanvasPosition = canvasPosition ?? ctx.toCanvas(screenPosition!);

    return Positioned(
      top: 10,
      left: 10,
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: Colors.black.withOpacity(0.7),
          borderRadius: BorderRadius.circular(4),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Screen: (${screenPosition!.dx.toStringAsFixed(1)}, ${screenPosition!.dy.toStringAsFixed(1)})',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontFamily: 'monospace',
              ),
            ),
            const SizedBox(height: 2),
            Text(
              'Canvas: (${computedCanvasPosition.dx.toStringAsFixed(1)}, ${computedCanvasPosition.dy.toStringAsFixed(1)})',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontFamily: 'monospace',
              ),
            ),
            const SizedBox(height: 2),
            Text(
              'Scale: ${ctx.scale.toStringAsFixed(2)}x',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontFamily: 'monospace',
              ),
            ),
            const SizedBox(height: 2),
            Text(
              'Offset: (${ctx.offset.dx.toStringAsFixed(1)}, ${ctx.offset.dy.toStringAsFixed(1)})',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontFamily: 'monospace',
              ),
            ),
            const SizedBox(height: 2),
            Text(
              'Memory: ${_formatBytes(ProcessInfo.currentRss, 2)}',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontFamily: 'monospace',
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _formatBytes(int bytes, int decimals) {
    if (bytes <= 0) return "0 B";
    const suffixes = ["B", "KB", "MB", "GB", "TB", "PB", "EB", "ZB", "YB"];
    var i = (log(bytes) / log(1024)).floor();
    return '${(bytes / pow(1024, i)).toStringAsFixed(decimals)} ${suffixes[i]}';
  }
}
