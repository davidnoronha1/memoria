import 'dart:math' as math;
import 'dart:ui';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:memoria/ctx.dart';
import 'package:memoria/utils/bin.dart';
import 'package:memoria/utils/mat4.dart';
import 'package:memoria/utils/math.dart';
import 'package:ulid/ulid.dart';
import 'package:vector_math/vector_math_64.dart' as vm;

typedef FromDbRecordFn = Future<dynamic> Function(Map<String, dynamic>);

abstract class BaseStroke {
  vm.Matrix4 transformationMatrix = vm.Matrix4.identity();
  Rect boundingBox;
  final bool isWidget = false;
  final String sid;

  BaseStroke(this.boundingBox, { String? sid }) : sid = sid ?? Ulid().toString() {
    assert(fromDbFn != null, 'fromDbFn must be set for BaseStroke subclasses (for ${this.runtimeType})');
    assert(strokeType != '<undefined>', 'strokeType must be set for BaseStroke subclasses (for ${this.runtimeType})');  
  }

  bool containsPoint(Offset point, {double tolerance = 5.0}) {
    return getVisualBoundingBox().inflate(tolerance).contains(point);
  }

  @nonVirtual
  Rect getUntransformedBoundingBox() {
    return boundingBox;
  }

  @nonVirtual
  Rect getVisualBoundingBox() {
    return TransformUtils.transformRect(
      getUntransformedBoundingBox(),
      transformationMatrix
    );
  }

  void applyTransformationMatrix(Context ctx, vm.Matrix4 mat) {
    transformationMatrix = mat;
  }

  void finalizeStroke() {}

  void draw(Canvas canvas, Size size) {}

   Future<Map<String, dynamic>> innerStateToDbRecord();
  Future<Map<String, dynamic>> toDbRecord() async {
    final vbb = getVisualBoundingBox();
    final mat = await innerStateToDbRecord();
    mat['SID'] = sid;
    mat['TRANSFORMATION_MATRIX'] = BinaryUtils.matrixToBlob(transformationMatrix);
    mat['BOUNDING_BOX_TOP'] = vbb.top;
    mat['BOUNDING_BOX_LEFT'] = vbb.left;
    mat['BOUNDING_BOX_WIDTH'] = vbb.width;
    mat['BOUNDING_BOX_HEIGHT'] = vbb.height;
    mat['BOUNDING_BOX'] = BinaryUtils.rectToBlob(boundingBox);
    return mat;
  }

  final String strokeType = '<undefined>';

  FromDbRecordFn? fromDbFn;
  Future<dynamic> createFromDbRecord(Map<String, dynamic> record) async {
    if (fromDbFn == null) {
      throw Exception('fromDb is not set for this stroke type ${runtimeType}');
    }
    return fromDbFn!(record);
  }
}
