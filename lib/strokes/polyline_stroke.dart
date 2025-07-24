import 'package:flutter/material.dart';
import 'package:memoria/strokes/generic_stroke.dart';

class PolylineStroke extends Stroke {
  final List<Offset> points;
  final Color color;
  final double strokeWidth;

  PolylineStroke({
    required this.points,
    this.color = Colors.blue,
    this.strokeWidth = 4.0,
    Matrix4? transformationMatrix,
  }) : super(transformationMatrix: transformationMatrix);

  // Add a factory method to create a PolylineStroke from a database map
  factory PolylineStroke.fromMap(Map<String, dynamic> map) {
    final pointsData = map['points'] as List<dynamic>;
    final points = pointsData.map((point) => Offset(point[0], point[1])).toList();

    return PolylineStroke(
      points: points,
      color: Color(map['color']),
      strokeWidth: map['strokeWidth'],
    );
  }

  // Add isErased property
  bool get isErased => points.isEmpty;

  @override
  void draw(Canvas canvas) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    if (points.isEmpty) return;

    // Save the current canvas state
    canvas.save();
    
    // Apply transformation matrix if it exists
    if (transformationMatrix != null) {
      canvas.transform(transformationMatrix!.storage);
    }

    if (points.length == 1) {
      // Draw a single point as a small circle
      canvas.drawCircle(points.first, strokeWidth / 2, paint);
    } else {
      // Draw polyline stroke
      final path = Path();
      path.moveTo(points.first.dx, points.first.dy);
      
      for (int i = 1; i < points.length; i++) {
        path.lineTo(points[i].dx, points[i].dy);
      }
      
      canvas.drawPath(path, paint);
    }
    
    // Restore the canvas state
    canvas.restore();
  }
}