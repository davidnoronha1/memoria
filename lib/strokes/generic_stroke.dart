import 'dart:ui';
import 'package:flutter/material.dart';

class Stroke {
  Matrix4? transformationMatrix;

  Stroke({this.transformationMatrix});

  void draw(Canvas canvas) {
    // This method should be implemented by subclasses
    throw UnimplementedError('draw() must be implemented by subclasses');
  }

  // Add a default isErased property
  bool get isErased => false;
}