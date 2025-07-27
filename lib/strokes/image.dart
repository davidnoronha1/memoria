import 'dart:async';
import 'dart:typed_data';
import 'dart:ui';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:memoria/ctx.dart';
import 'package:memoria/db/database.dart';
import 'package:memoria/utils/bin.dart';
import 'package:memoria/utils/mat4.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:vector_math/vector_math_64.dart' as vm;
import 'dart:math' as math;
import 'package:memoria/strokes/stroke.dart';
import 'package:memoria/utils/math.dart';

/// A Stroke implementation that renders an image with transform support
class ImageStroke extends Stroke {
  ui.Image image;
 

  ImageStroke({required Offset topLeft, required this.image, String? sid}): super(Rect.zero, sid: sid) {
    // Initialize transformation matrix to identity
    transformationMatrix = vm.Matrix4.identity();
    boundingBox = Rect.fromLTWH(
      topLeft.dx,
      topLeft.dy,
      math.min(640, image.width.toDouble()),
      math.min(480, image.height.toDouble()),
    );
  }

  @override
  void draw(Canvas canvas, Size size) {
    // Save canvas state and apply stroke's transform
    // TransformUtils.untransformRect(rect, mat)
    canvas.save();
    canvas.transform(transformationMatrix.storage);

    // Draw the image within its bounding box
    final paint = Paint();
    canvas.drawImageRect(
      image,
      Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
      boundingBox,
      paint,
    );

    canvas.restore();
  }


  @override
  void finalizeStroke() {
    // No-op: boundingBox is set at creation and updated on transform
  }

  @override
  Future<Map<String, dynamic>> innerStateToDbRecord() async {
    // Serialize the image to a byte array

    return {
      'IMAGE_DATA': await BinaryUtils.imageToBlob(image),
    };
    }

    static Future<dynamic> fromDbRecord(Map<String, dynamic> d) async {
    // Deserialize the image from byte array
    // print('DB Record: ${d.toString()}');
    final boundingBox = BinaryUtils.rectFromBlob(d['BOUNDING_BOX']);
    final transformationMatrix = BinaryUtils.matrixFromBlob(d['TRANSFORMATION_MATRIX']);
    final imageData = d['IMAGE_DATA'] as Uint8List;
    final image = await BinaryUtils.imageFromBlob(imageData);
    if (image == null) {
      throw Exception('Failed to load image from database');
    }
    final stroke = ImageStroke(topLeft: boundingBox.topLeft, image: image, sid: d['SID']);
    stroke.boundingBox = boundingBox;
    stroke.transformationMatrix = transformationMatrix;
    print("Loaded ImageStroke from DB with SID: ${stroke.sid}, boundingBox: $boundingBox");
    return stroke;
  }

  @override
  String get strokeType => 'IMAGE';

  @override
  Future<dynamic> Function(Map<String, dynamic>) get fromDbFn => fromDbRecord;
}
