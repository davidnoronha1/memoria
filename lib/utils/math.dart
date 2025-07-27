import 'dart:math';

import 'package:flutter/material.dart';
import 'package:vector_math/vector_math_64.dart';

class MathUtils {
  /// Checks if a line segment intersects with a circle
  static bool lineSegmentIntersectsCircle(Offset p1, Offset p2, Offset center, double radius) {
    // Vector from p1 to p2
    final dx = p2.dx - p1.dx;
    final dy = p2.dy - p1.dy;
    
    // Vector from p1 to center
    final fx = center.dx - p1.dx;
    final fy = center.dy - p1.dy;
    
    final a = dx * dx + dy * dy;
    final b = 2 * (fx * dx + fy * dy);
    final c = fx * fx + fy * fy - radius * radius;
    
    final discriminant = b * b - 4 * a * c;
    if (discriminant < 0) {
      return false;
    }
    
    final discriminantSqrt = sqrt(discriminant);
    final t1 = (-b - discriminantSqrt) / (2 * a);
    final t2 = (-b + discriminantSqrt) / (2 * a);
    
    // Check if intersection is on the line segment
    return (t1 >= 0 && t1 <= 1) || (t2 >= 0 && t2 <= 1);
  }

  /// Calculates the distance from a point to a line segment
  static double distanceFromPointToLineSegment(Offset point, Offset lineStart, Offset lineEnd) {
    final dx = lineEnd.dx - lineStart.dx;
    final dy = lineEnd.dy - lineStart.dy;
    
    // If the line segment is actually a point
    if (dx == 0 && dy == 0) {
      return (point - lineStart).distance;
    }
    
    // Parameter t represents position along the line segment
    final t = ((point.dx - lineStart.dx) * dx + (point.dy - lineStart.dy) * dy) / (dx * dx + dy * dy);
    
    // Clamp t to [0, 1] to stay within the line segment
    final clampedT = t.clamp(0.0, 1.0);
    
    // Find the closest point on the line segment
    final closestPoint = Offset(
      lineStart.dx + clampedT * dx,
      lineStart.dy + clampedT * dy,
    );
    
    return (point - closestPoint).distance;
  }

  static Offset transformPoint(Offset point, Matrix4 matrix) {
    final transformed = matrix.transform3(Vector3(point.dx, point.dy, 0));
    return Offset(transformed.x, transformed.y);
  }

  static Offset untransformPoint(Offset point, Matrix4 matrix) {
    final inverseMatrix = matrix.clone()..invert();
    final transformed = inverseMatrix.transform3(Vector3(point.dx, point.dy, 0));
    return Offset(transformed.x, transformed.y);
  }

  static Offset replaceTransformForPt(Offset point, Matrix4 old, Matrix4 new_mat) {
    return MathUtils.transformPoint(MathUtils.untransformPoint(point, old), new_mat);
  }
}
