import 'dart:typed_data';
import 'dart:ui';

import 'package:memoria/utils/bin.dart' show BinaryUtils;
import 'package:vector_math/vector_math_64.dart';
import 'dart:math' as math;

class MatrixUtils {
  
  /// Extracts only the translation component from a Matrix4 and returns a new Matrix4
  static Matrix4 extractTranslation(Matrix4 matrix) {
    final translation = Matrix4.identity();
    translation.setTranslation(matrix.getTranslation());
    return translation;
  }

  static double getScaleX(Matrix4 matrix) {
  final scaleX = Vector3(matrix.entry(0, 0), matrix.entry(1, 0), matrix.entry(2, 0)).length;
  return scaleX;
}

  static Offset transformPoint(Offset point, Matrix4 matrix) {
    final transformed = matrix.transform3(Vector3(point.dx, point.dy, 0.0));
    return Offset(transformed.x, transformed.y);
  }

 static double getScaleY(Matrix4 matrix) {
  final scaleY = Vector3(matrix.entry(0, 1), matrix.entry(1, 1), matrix.entry(2, 1)).length;
  return scaleY;
}

  static double getZRotationFromMatrix4(Matrix4 matrix) {
  // atan2(row 1, col 0, row 0, col 0)
  return math.atan2(matrix.entry(1, 0), matrix.entry(0, 0)); // in radians
}

  /// Extracts only the rotation component from a Matrix4 and returns a new Matrix4
  static Matrix4 extractRotation(Matrix4 matrix) {
    final rotation = Matrix4.identity();
    
    // Decompose the matrix to get rotation quaternion
    final translation = Vector3.zero();
    final quaternion = Quaternion.identity();
    final scale = Vector3.zero();
    
    matrix.decompose(translation, quaternion, scale);
    
    // Create a new matrix with only the rotation
    rotation.setFromTranslationRotationScale(
      Vector3.zero(),  // No translation
      quaternion,      // Only rotation
      Vector3.all(1.0) // No scaling
    );
    
    return rotation;
  }

  /// Extracts only the scale component from a Matrix4 and returns a new Matrix4
  static Matrix4 extractScale(Matrix4 matrix) {
    final scale = Matrix4.identity();
    
    // Calculate scale from the matrix
    final scaleVector = Vector3.zero();
    matrix.decompose(Vector3.zero(), Quaternion.identity(), scaleVector);
    
    // Create a new matrix with only the scale
    scale.setFromTranslationRotationScale(
      Vector3.zero(),        // No translation
      Quaternion.identity(), // No rotation
      scaleVector           // Only scale
    );
    
    return scale;
  }

  /// Transforms a Rect using a Matrix4 transformation
  static Rect transformRect(Rect rect, Matrix4 matrix) {
    // Get the four corners of the rectangle
    final topLeft = Vector3(rect.left, rect.top, 0.0);
    final topRight = Vector3(rect.right, rect.top, 0.0);
    final bottomLeft = Vector3(rect.left, rect.bottom, 0.0);
    final bottomRight = Vector3(rect.right, rect.bottom, 0.0);
    
    // Transform all corners
    final transformedTopLeft = matrix.transform3(topLeft);
    final transformedTopRight = matrix.transform3(topRight);
    final transformedBottomLeft = matrix.transform3(bottomLeft);
    final transformedBottomRight = matrix.transform3(bottomRight);
    
    // Find the bounding box of the transformed corners
    final minX = [transformedTopLeft.x, transformedTopRight.x, 
                  transformedBottomLeft.x, transformedBottomRight.x].reduce((a, b) => a < b ? a : b);
    final maxX = [transformedTopLeft.x, transformedTopRight.x, 
                  transformedBottomLeft.x, transformedBottomRight.x].reduce((a, b) => a > b ? a : b);
    final minY = [transformedTopLeft.y, transformedTopRight.y, 
                  transformedBottomLeft.y, transformedBottomRight.y].reduce((a, b) => a < b ? a : b);
    final maxY = [transformedTopLeft.y, transformedTopRight.y, 
                  transformedBottomLeft.y, transformedBottomRight.y].reduce((a, b) => a > b ? a : b);
    
    return Rect.fromLTRB(minX, minY, maxX, maxY);
    // return Rect.fromLTRB(transformedTopLeft[0], transformedTopLeft[1], transformedBottomRight[0], transformedBottomRight[1]);
  }

  static Rect untransformRect(Rect rect, Matrix4 mat) {
    var invMat = Matrix4.inverted(mat);
    return transformRect(rect, invMat);
  }
}

extension MatrixUtilsExt on Matrix4 {
  Matrix4 get rotationMatrix => MatrixUtils.extractRotation(this);
  Matrix4 get scaleMatrix => MatrixUtils.extractScale(this);
  Rect transformRect(Rect rect) => MatrixUtils.transformRect(rect, this);
  Offset transformPoint(Offset point) => MatrixUtils.transformPoint(point, this);
  Rect untransformRect(Rect rect) => MatrixUtils.untransformRect(rect, this);
  double get scaleX => MatrixUtils.getScaleX(this);
  double get scaleY => MatrixUtils.getScaleY(this);
  double get zRotation => MatrixUtils.getZRotationFromMatrix4(this);
  Matrix4 get translationMatrix => MatrixUtils.extractTranslation(this);
  Uint8List get asBlob => BinaryUtils.matrixToBlob(this);
}