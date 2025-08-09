import 'dart:math' as math;
import 'dart:ui';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:memoria/ctx.dart';
import 'package:memoria/db/database.dart';
import 'package:memoria/utils/bin.dart';
import 'package:memoria/utils/mat4.dart';
import 'package:memoria/utils/math.dart';
import 'package:ulid/ulid.dart';
import 'package:vector_math/vector_math_64.dart' as vm;

typedef FromDbRecordFn = Future<BaseStroke?> Function(Map<String, dynamic>);

abstract class BaseStroke {
  vm.Matrix4 transformationMatrix = vm.Matrix4.identity();
  Rect boundingBox;
  final bool isWidget = false;
  final bool isTransient = false;
  final String sid;

  BaseStroke(this.boundingBox, { String? sid }) : sid = sid ?? Ulid().toString() {
    // assert(fromDbFn != null, 'fromDbFn must be set for BaseStroke subclasses (for ${this.runtimeType})');
    assert(strokeType != '<undefined>', 'strokeType must be set for BaseStroke subclasses (for $runtimeType)');  
  }

  bool containsPoint(Offset point, {double tolerance = 5.0}) {
    return visualBoundingBox.inflate(tolerance).contains(point);
  }

  Rect get visualBoundingBox => transformationMatrix.transformRect(boundingBox);
  Rect get untransformedBoundingBox => boundingBox;

  void applyTransformationMatrix(Context ctx, vm.Matrix4 mat) {
    transformationMatrix = mat;
  }

  void finalizeStroke() {
    DatabaseContext.insertStrokeInTable(this);
  }

  void draw(Canvas canvas, Size size);

  @override
  bool operator==(Object st) {
    if (st is! BaseStroke) return false;
    return st.sid == sid;
  }

  
  @override
  int get hashCode => sid.hashCode;

  Future<Map<String, dynamic>> innerStateToDbRecord();
  FromDbRecordFn? fromDbFnImpl;
  Future<Map<String, dynamic>> toDbRecord() async {
    final vbb = visualBoundingBox;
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

  Future<BaseStroke?> clone() async {
    assert(fromDbFnImpl != null, 'fromDbFnImpl must be set for BaseStroke subclasses (for ${this.runtimeType})');
    final dbRecord = await toDbRecord();
    dbRecord['SID'] = Ulid().toString();
    final copy = await this.fromDbFnImpl!(dbRecord);
    if (copy == null) {
      throw Exception('Failed to clone stroke: $sid');
    }
    copy!.boundingBox = boundingBox;
    copy.transformationMatrix = transformationMatrix.clone();
    print('Cloned stroke: $sid to ${copy.sid} [${this.runtimeType}]');
    return copy;
  }

  final String strokeType = '<undefined>';
}
