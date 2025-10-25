import 'dart:async';
import 'dart:typed_data';
import 'dart:ui';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:memoria/db/database.dart';
import 'package:memoria/utils/bin.dart';
import 'package:vector_math/vector_math_64.dart' as vm;
import 'dart:math' as math;
import 'package:memoria/strokes/stroke.dart';
import '../ctx.dart';
import 'package:cross_file/cross_file.dart';

/// A Stroke implementation that renders an image with transform support
class ImageStroke extends BaseStroke {
  ui.Image? image;
  int? assetId;

  // Static cache shared across all ImageStroke instances
  static final Map<int, ui.Image> _imageCache = {};
  static final Map<int, Future<ui.Image?>> _pendingImageLoads = {};

  ImageStroke({required Offset topLeft, this.image, this.assetId, String? sid}): super(Rect.zero, sid: sid) {
    // Initialize transformation matrix to identity
    transformationMatrix = vm.Matrix4.identity();
    if (image != null) {
      boundingBox = Rect.fromLTWH(
        topLeft.dx,
        topLeft.dy,
        math.min(640, image!.width.toDouble()),
        math.min(480, image!.height.toDouble()),
      );
    } else {
      boundingBox = Rect.fromLTWH(topLeft.dx, topLeft.dy, 640, 480);
    }
  }

  @override
  void draw(Canvas canvas, Size size) {
    // Load image lazily if needed
    if (image == null && assetId != null) {
      _loadImageAsync();
      return; // Skip drawing this frame, will draw on next frame when loaded
    }

    if (image == null) return;

    // Save canvas state and apply stroke's transform
    canvas.save();
    canvas.transform(transformationMatrix.storage);

    // Draw the image within its bounding box
    final paint = Paint();
    canvas.drawImageRect(
      image!,
      Rect.fromLTWH(0, 0, image!.width.toDouble(), image!.height.toDouble()),
      boundingBox,
      paint,
    );

    canvas.restore();
  }

  void _loadImageAsync() async {
    if (assetId != null && image == null) {
      final loadedImage = await loadImage(assetId!);
      if (loadedImage != null) {
        image = loadedImage;
        // Update bounding box if it wasn't set properly
        if (boundingBox.width == 640 && boundingBox.height == 480) {
          boundingBox = Rect.fromLTWH(
            boundingBox.left,
            boundingBox.top,
            math.min(640, image!.width.toDouble()),
            math.min(480, image!.height.toDouble()),
          );
        }
      }
    }
  }

  static Future<ui.Image?> loadImage(int assetId) async {
    // Check if already cached - return the SAME instance
    if (_imageCache.containsKey(assetId)) {
      return _imageCache[assetId];
    }

    // Check if already loading - await the SAME future to get the SAME image
    if (_pendingImageLoads.containsKey(assetId)) {
      return await _pendingImageLoads[assetId];
    }

    // Start loading and cache the future to prevent duplicate loads
    final loadFuture = _loadImageFromDatabase(assetId);
    _pendingImageLoads[assetId] = loadFuture;

    try {
      final image = await loadFuture;
      return image;
    } finally {
      // Remove from pending loads when done
      _pendingImageLoads.remove(assetId);
    }
  }

  static Future<ui.Image?> _loadImageFromDatabase(int assetId) async {
    // Load from database
    final asset = await DatabaseContext.getAsset(assetId);
    if (asset == null) {
      return null;
    }

    final imageData = asset['DATA'] as Uint8List;
    final image = await BinaryUtils.imageFromBlob(imageData);
    
    if (image != null) {
      // Always cache the image so all ImageStrokes share the same instance
      _imageCache[assetId] = image;
    }

    return image;
  }

  static void clearImageCache() {
    _imageCache.clear();
    _pendingImageLoads.clear();
  }

  @override
  Future<Map<String, dynamic>> innerStateToDbRecord() async {
    // If we have an image but no assetId, serialize the image to a byte array
    if (image != null) {
      return {
        'IMAGE_DATA': await BinaryUtils.imageToBlob(image!),
      };
    } else {
      // This shouldn't happen, but handle gracefully
      throw Exception('ImageStroke has no image data to serialize');
    }
  }

  static Future<ImageStroke?> fromDbRecordFn(Map<String, dynamic> d) async {
    final boundingBox = BinaryUtils.rectFromBlob(d['BOUNDING_BOX']);
    final transformationMatrix = BinaryUtils.matrixFromBlob(d['TRANSFORMATION_MATRIX']);
    
    // Check if we have IMAGE_DATA (old format) or ASSET_AID (new format)
    if (d.containsKey('IMAGE_DATA')) {
      // Old format - load image directly
      final imageData = d['IMAGE_DATA'] as Uint8List;
      final image = await BinaryUtils.imageFromBlob(imageData);
      if (image == null) {
        throw Exception('Failed to load image from database');
      }
      final stroke = ImageStroke(topLeft: boundingBox.topLeft, image: image, sid: d['SID']);
      stroke.boundingBox = boundingBox;
      stroke.transformationMatrix = transformationMatrix;
      return stroke;
    } else {
      // New format - use asset ID for lazy loading
      final assetId = d['ASSET_AID'] as int;
      final stroke = ImageStroke(topLeft: boundingBox.topLeft, assetId: assetId, sid: d['SID']);
      stroke.boundingBox = boundingBox;
      stroke.transformationMatrix = transformationMatrix;
      return stroke;
    }
  }

  static Future<void> createImageStroke(Context ctx, Offset position, XFile file) async {
    try {
      final bytes = await file.readAsBytes();
      final codec = await ui.instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();
      final image = frame.image;

      final imageStroke = ImageStroke(topLeft: position, image: image);
      ctx.strokes.finalizeAndInsertStroke(imageStroke);
    } catch (e) {
      print('Error loading image: $e');
    }
  }

  @override
  String get strokeType => 'IMAGE';

  @override
  FromDbRecordFn get fromDbFnImpl => fromDbRecordFn;
}
