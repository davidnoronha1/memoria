import 'dart:typed_data';
import 'dart:ui';
import 'package:memoria/utils/bin.dart';
import 'package:memoria/strokes/stroke.dart';
import 'package:vector_math/vector_math_64.dart' show Vector3;

class PolylineStroke extends BaseStroke {

  @override
  void draw(Canvas canvas, Size size) {
    canvas.save();
    canvas.transform(transformationMatrix.storage);

    canvas.drawRawPoints(PointMode.polygon, points, paint);
    canvas.restore();
  }

  double _distancePointToSegment(Offset p, Offset v, Offset w) {
    final l2 = (v - w).distanceSquared;
    if (l2 == 0.0) return (p - v).distance; // v == w case
    var t = ((p - v).dx * (w - v).dx + (p - v).dy * (w - v).dy) / l2;
    t = t.clamp(0.0, 1.0);
    final projection = Offset(v.dx + t * (w - v).dx, v.dy + t * (w - v).dy);
    return (p - projection).distance;
  }

  /// Checks if a point is within the stroke width distance of the polyline
  @override
  bool containsPointForSelection(Offset point, {double tolerance = 4.0}) {
    // Transform the point to local coordinates
    final inv = transformationMatrix.clone();
    inv.invert();
    final localPoint = inv.transform3(Vector3(point.dx, point.dy, 0.0));
    final localOffset = Offset(localPoint.x, localPoint.y);
    
    for (int i = 0; i < points.length - 4; i += 2) {
      final p1 = Offset(points[i], points[i + 1]);
      final p2 = Offset(points[i + 2], points[i + 3]);
      final distance = _distancePointToSegment(localOffset, p1, p2);
      if (distance <= paint.strokeWidth / 2 + tolerance) {
        return true;
      }
    }
    return false;
  }

  @override
  void finalizeStroke() {
    super.finalizeStroke();
    x0 = double.infinity;
    x1 = double.negativeInfinity;

    y0 = double.infinity;
    y1 = double.negativeInfinity;

    for (int i = 0; i < points.length; i += 2) {
      final pt = Offset(points[i], points[i + 1]);
      if (pt.dx < x0) x0 = pt.dx;
      if (pt.dy < y0) y0 = pt.dy;
      if (pt.dx > x1) x1 = pt.dx;
      if (pt.dy > y1) y1 = pt.dy;
    }

    boundingBox = Rect.fromLTRB(x0, y0, x1, y1);
  }

  double x0 = 0, x1 = 0, y0 = 0, y1 = 0;
  Float32List points;
  Paint paint = Paint();

  PolylineStroke(this.points, Color color, double strokeWidth, { String? sid }): super(Rect.zero, sid: sid) {
    paint = paint
      ..color = color
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
  }


  @override
  Future<Map<String, dynamic>> innerStateToDbRecord() async {
    return {
   
      'POINTS': BinaryUtils.f32ListToBlob(points),
      'COLOR': paint.color.toARGB32(),
      'STROKE_WIDTH': paint.strokeWidth,

    };
  }
  
  static Future<PolylineStroke?> fromDbRecordFn(Map<String, dynamic> d) async {
    final pointsBlob = d['POINTS'] as Uint8List;
    final points = BinaryUtils.blobTof32List(pointsBlob);

    // print("DB Record:");
    // BinaryUtils.printMapTypes(  d);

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
  FromDbRecordFn get fromDbFnImpl => fromDbRecordFn;
}