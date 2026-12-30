import 'dart:typed_data';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:memoria/strokes/stroke.dart';
import 'package:memoria/utils/bin.dart';

// Work in progress: Bézier strokes are produced offline by memoria-optimizer
// and rendering/editing them is not fully working yet.

class BStroke extends BaseStroke {
  double strokeWidth;
  Color color;
  List<List<Offset>> bezierCurves; // N curves, each with 3 control points (P0, P1, P2)

  @override
  final String strokeType = 'BCURVE';

  BStroke({
    required Rect boundingBox,
    required this.strokeWidth,
    required this.color,
    required this.bezierCurves,
    String? sid,
    required this.replacedSid
  }) : super(boundingBox, sid: sid) {
    fromDbFnImpl = fromDbRecordFn;
  }
@override
void draw(Canvas canvas, Size size, {bool debugDrawPoints = false}) {
  canvas.save();
  canvas.transform(transformationMatrix.storage);

  final paint = Paint()
    ..color = color
    ..strokeWidth = strokeWidth
    ..style = PaintingStyle.stroke;

  final path = Path();

  for (final curve in bezierCurves) {
    if (curve.length == 4) {
      final p0 = curve[0];
      final p1 = curve[1];
      final p2 = curve[2];
      final p3 = curve[3];

      path.moveTo(p0.dx, p0.dy);
      path.cubicTo(
        p1.dx, p1.dy,
        p2.dx, p2.dy,
        p3.dx, p3.dy,
      );
    }
  }

  canvas.drawPath(path, paint);
  canvas.restore();
}

static Uint8List _bezierPointsToBlob(List<List<Offset>> bezierPoints) {
  // Each curve: 4 points × 2 floats = 8 floats → 8 × 4 bytes = 32 bytes
  final byteData = ByteData(bezierPoints.length * 32);

  var offset = 0;
  for (final curve in bezierPoints) {
    for (final point in curve) {
      byteData.setFloat32(offset, point.dx, Endian.little);
      byteData.setFloat32(offset + 4, point.dy, Endian.little);
      offset += 8; // 2 floats = 8 bytes
    }
  }

  return byteData.buffer.asUint8List();
}

  @override
  Future<Map<String, dynamic>> innerStateToDbRecord() async {
    return {
      'STROKE_WIDTH': strokeWidth,
      'COLOR': color.value,
      'BEZIER_POINTS': _bezierPointsToBlob(bezierCurves),
      'REPLACES_SID': replacedSid, // Store the replaced SID if any
    };
  }

  /// Deserializes bezier points from a blob
  static List<List<Offset>> _bezierPointsFromBlob(Uint8List blob) {
    final byteData = ByteData.sublistView(blob);
    final curveCount = byteData.getUint32(0, Endian.little); // Read the count from the first 4 bytes
    final bezierPoints = <List<Offset>>[];
    
    var offset = 4;
    for (var i = 0; i < curveCount; i++) {
      final curve = <Offset>[];
      for (var j = 0; j < 4; j++) {
        final dx = byteData.getFloat32(offset, Endian.little);
        offset += 4;
        final dy = byteData.getFloat32(offset, Endian.little);
        offset += 4;
        curve.add(Offset(dx, dy));
      }
      bezierPoints.add(curve);
    }
    
    return bezierPoints;
  }

  String replacedSid;

  /// Creates a BStroke from a database record
  static Future<BStroke?> fromDbRecordFn(Map<String, dynamic> record) async {
    try {
      final transformationMatrix = BinaryUtils.matrixFromBlob(record['TRANSFORMATION_MATRIX']);
      final boundingBox = BinaryUtils.rectFromBlob(record['BOUNDING_BOX']);
      final strokeWidth = (record['STROKE_WIDTH'] as num).toDouble();
      final color = Color(record['COLOR'] as int);
      final bezierPoints = _bezierPointsFromBlob(record['BEZIER_POINTS']);
      final sid = record['SID'] as String;

      // print('Creating BStroke from DB record: $sid, ${bezierPoints.length} curves [Got ${record['BEZIER_POINTS'].length} bytes]');

      final stroke = BStroke(
        boundingBox: boundingBox,
        strokeWidth: strokeWidth,
        color: color,
        bezierCurves: bezierPoints,
        sid: sid,
        replacedSid: record['REPLACES_SID'] as String? ?? '', // Handle optional replaced SID
      );

      stroke.transformationMatrix = transformationMatrix;
      return stroke;
    } catch (e) {
      print('Error creating BStroke from DB record: $e');
      return null;
    }
  }

  /// Calculates the bounding box for a set of bezier curves
  static Rect calculateBoundingBox(List<List<Offset>> bezierPoints, double strokeWidth) {
    if (bezierPoints.isEmpty) return Rect.zero;

    double minX = double.infinity;
    double minY = double.infinity;
    double maxX = double.negativeInfinity;
    double maxY = double.negativeInfinity;

    for (final curve in bezierPoints) {
      for (final point in curve) {
        minX = minX < point.dx ? minX : point.dx;
        minY = minY < point.dy ? minY : point.dy;
        maxX = maxX > point.dx ? maxX : point.dx;
        maxY = maxY > point.dy ? maxY : point.dy;
      }
    }

    // Expand by half stroke width on all sides
    final halfStroke = strokeWidth / 2;
    return Rect.fromLTRB(
      minX - halfStroke,
      minY - halfStroke,
      maxX + halfStroke,
      maxY + halfStroke,
    );
  }
}
