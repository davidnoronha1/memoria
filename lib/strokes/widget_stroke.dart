import 'package:flutter/material.dart' as vm;
import 'package:flutter/widgets.dart';
import 'package:memoria/ctx.dart';
import 'package:memoria/strokes/stroke.dart';
import 'package:memoria/utils/bin.dart';
import 'package:memoria/utils/mat4.dart';
import 'package:vector_math/vector_math_64.dart' as vm;

abstract class WidgetStroke extends BaseStroke {
  final Widget innerWidget;
  WidgetStroke(this.innerWidget, Rect bb, { String? sid }): super(bb, sid: sid);

  @override
  bool get isWidget => true;

  @override
  void applyTransformationMatrix(Context ctx, vm.Matrix4 mat) {
    vm.Vector3 translation = vm.Vector3.zero(); vm.Quaternion rotation = vm.Quaternion.identity(); vm.Vector3 scale = vm.Vector3.zero();
    mat.decompose(translation, rotation, scale);

    boundingBox = TransformUtils.transformRect(
      boundingBox,
      mat
    );
    
    ctx.renderRenderCanvas?.markNeedsLayout(); 
  }

  @override
  void finalizeStroke() {}
    // For widgets, we can use the widget's bounding box to check if the point is

  
}