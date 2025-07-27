import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:memoria/strokes/stroke.dart';
import 'package:memoria/utils/bin.dart';
import 'package:vector_math/vector_math_64.dart' show Matrix4;

typedef FromJSONInnerStateFn = Future<dynamic> Function(String, Rect, Matrix4, String);

mixin GenericStrokeState on BaseStroke {
  /// Returns the inner state of the widget stroke, which can be used for serialization.
  Future<String> getJSONInnerState();

  /// Creates a new instance of the stroke from the inner state.
  FromJSONInnerStateFn? fromJSONInnerStateFn;


  // @nonVirtual
  

  @override
  @nonVirtual
  Future<Map<String, dynamic>> innerStateToDbRecord() async {
    assert(fromJSONInnerStateFn != null, 'fromJSONInnerStateFn must be set for GenericStrokeState subclasses (for ${this.runtimeType})');
    return {
      
      'WIDGET_STATE': await getJSONInnerState(),
      'SUB_TYPE': strokeType,

    };
  }
}