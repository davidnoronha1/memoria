import 'dart:typed_data';
import 'dart:ui';
import 'package:memoria/utils/bin.dart';
import 'package:memoria/strokes/stroke.dart';

class PolylineStroke extends BaseStroke {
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

    // final bbPaint = Paint()
    //   ..color = Colors.red.withOpacity(0.3)
    //   ..style = PaintingStyle.fill;
    // canvas.drawRect(boundingBox, bbPaint);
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
    for (int i = 0; i < points.length - 1; i++) {
      final p1 = points[i];
      final p2 = points[i + 1];
      final distance = _distancePointToSegment(point, p1, p2);
      if (distance <= strokeWidth / 2 + tolerance) {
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
  
  static Future<PolylineStroke?> fromDbRecordFn(Map<String, dynamic> d) async {
    final pointsBlob = d['POINTS'] as Uint8List;
    final points = BinaryUtils.offsetsFromBlob(pointsBlob);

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