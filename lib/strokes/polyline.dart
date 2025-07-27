import 'dart:typed_data';
import 'dart:ui';
import 'package:flutter/material.dart' show Colors;
import 'package:memoria/ctx.dart';
import 'package:memoria/utils/bin.dart';
import 'package:memoria/utils/mat4.dart';
import 'package:vector_math/vector_math_64.dart' as vm;
import 'dart:math' as math;
import 'package:memoria/strokes/stroke.dart';
import 'package:memoria/utils/math.dart';

class PolylineStroke extends Stroke {
  @override
  void draw(Canvas canvas, Size size) {

    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..isAntiAlias = true
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    final path = Path();
    if (points.isNotEmpty) {
      path.moveTo(points.first.dx, points.first.dy);
      for (final point in points.skip(1)) {
        path.lineTo(point.dx, point.dy);
      }
    }

    canvas.save();
    canvas.transform(transformationMatrix.storage);
    canvas.drawPath(path, paint);

    final bbPaint = Paint()
      ..color = Colors.red.withOpacity(0.3)
      ..style = PaintingStyle.fill;
    canvas.drawRect(boundingBox, bbPaint);
    canvas.restore();
  }

  @override
  void applyTransformationMatrix(Context ctx, vm.Matrix4 mat) {
    transformationMatrix = mat;
  }

  /// Checks if a point is within the stroke width distance of the polyline

  @override
  void finalizeStroke() {
    x0 = double.infinity;
    x1 = double.negativeInfinity;

    y0 = double.infinity;
    y1 = double.negativeInfinity;

    for (final pt in points) {
      if (pt.dx < x0) x0 = pt.dx;
      if (pt.dy < y0) y0 = pt.dy;
      if (pt.dx > x1) x1 = pt.dx;
      if (pt.dy > y1) y1 = pt.dy;
    }

    boundingBox = Rect.fromLTRB(x0, y0, x1, y1);
  }

  double x0 = 0, x1 = 0, y0 = 0, y1 = 0;
  List<Offset> points;
  Color color;
  double strokeWidth;
  PolylineStroke(this.points, this.color, this.strokeWidth, { String? sid }): super(Rect.zero, sid: sid);

  @override
  Future<Map<String, dynamic>> innerStateToDbRecord() async {
    return {
   
      'POINTS': BinaryUtils.offsetsToBlob(points),
      'COLOR': color.toARGB32(),
      'STROKE_WIDTH': strokeWidth,

    };
  }

  
  static Future<PolylineStroke?> fromDbRecord(Map<String, dynamic> d) async {
    final pointsBlob = d['POINTS'] as Uint8List;
    final points = BinaryUtils.offsetsFromBlob(pointsBlob);

    print("DB Record:");
    BinaryUtils.printMapTypes(  d);

    final boundingBox = BinaryUtils.rectFromBlob(d['BOUNDING_BOX']);
    final transformationMatrix = BinaryUtils.matrixFromBlob(d['TRANSFORMATION_MATRIX'] as Uint8List);
    final colorValue = d['COLOR'] as int;
    final strokeWidth = d['STROKE_WIDTH'] as double;

    return PolylineStroke(points, Color(colorValue), strokeWidth, sid: d['SID'])
      ..boundingBox = boundingBox
      ..transformationMatrix = transformationMatrix;
  }

  @override
  String get strokeType => 'POLYLINE';

  @override
  FromDbRecordFn get fromDbFn => fromDbRecord;
}