import 'dart:async';
import 'dart:typed_data';
import 'dart:ui';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:memoria/db/assetloader.dart';
import 'package:memoria/db/database.dart';
import 'package:memoria/utils/bin.dart';
import 'package:vector_math/vector_math_64.dart' as vm;
import 'dart:math' as math;
import 'package:memoria/strokes/stroke.dart';
import '../ctx.dart';
import 'package:cross_file/cross_file.dart';

/// A Stroke implementation that renders an image with transform support
class ImageStroke extends BaseStroke {
  ui.Image? _image;
  int? assetId;

  // Static cache shared across all ImageStroke instances
  Future<ui.Image> get image async {
    _image ??= await _loadImageAsync();
    return _image!;
  }

  ImageStroke(this._image, {required Offset topLeft, this.assetId, String? sid}): super(Rect.zero, sid: sid) {
    // Initialize transformation matrix to identity
    transformationMatrix = vm.Matrix4.identity();
    if (_image != null) {
      boundingBox = Rect.fromLTWH(
        topLeft.dx,
        topLeft.dy,
        _image!.width.toDouble(),
        _image!.height.toDouble(),
      );
    } else {
      boundingBox = Rect.fromLTWH(topLeft.dx, topLeft.dy, 640, 480);
    }
  }

  @override
  void draw(Canvas canvas, Size size) {
    if (_image == null) {
      _loadImageAsync();
    }

    // Load image lazily if needed
    // Save canvas state and apply stroke's transform
    canvas.save();
    canvas.transform(transformationMatrix.storage);

    // Draw the image within its bounding box
    final paint = Paint();
    canvas.drawImageRect(
      _image!,
      Rect.fromLTWH(0, 0, _image!.width.toDouble(), _image!.height.toDouble()),
      boundingBox,
      paint,
    );

    canvas.restore();
  }

  Future<ui.Image?> _loadImageAsync() async {
    if (_image != null) return _image;
    if (assetId != null) {
      // Load from database
      final asset = await AssetLoader.loadAssetData(assetId!);
      if (asset != null) {
        final loadedImage = await BinaryUtils.imageFromBlob(asset);
        if (loadedImage != null) {
          _image = loadedImage;
          // Update bounding box if it wasn't set properly
          if (boundingBox.width == 640 && boundingBox.height == 480) {
            boundingBox = Rect.fromLTWH(
              boundingBox.left,
              boundingBox.top,
              math.min(640, _image!.width.toDouble()),
              math.min(480, _image!.height.toDouble()),
            );
          }
        }
      }
    }
    return _image;
  }

  @override
  Future<Map<String, dynamic>> innerStateToDbRecord() async {
    final imageBlob = await BinaryUtils.imageToBlob(await image);
    final aid = DatabaseContext.insertAsset('IMAGE', 'image/avif', null, imageBlob);
    return {
      'ASSET_AID': aid
    };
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
      final stroke = ImageStroke(image, topLeft: boundingBox.topLeft, sid: d['SID']);
      stroke.boundingBox = boundingBox;
      stroke.transformationMatrix = transformationMatrix;
      return stroke;
    } else {
      // New format - use asset ID for lazy loading
      final assetId = d['ASSET_AID'] as int;
      final stroke = ImageStroke(null, topLeft: boundingBox.topLeft, assetId: assetId, sid: d['SID']);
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

      final imageStroke = ImageStroke(image, topLeft: position);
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
