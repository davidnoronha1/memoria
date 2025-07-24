import 'package:flutter/material.dart';
import 'package:memoria/strokes/polyline_stroke.dart';
import 'package:memoria/tools/generic_tool.dart';

class PenTool extends Tool {
  Color currentColor;
  double currentStrokeWidth;
  PolylineStroke? _currentStroke;
  bool _isDrawing = false;

  PenTool({
    this.currentColor = Colors.black,
    this.currentStrokeWidth = 3.0,
  }) : super(name: 'Pen', iconPath: 'icons/pen.png');

  bool get isDrawing => _isDrawing;
  PolylineStroke? get currentStroke => _currentStroke;

  void startDrawing(Offset position) {
    _isDrawing = true;
    _currentStroke = PolylineStroke(
      points: [position],
      color: currentColor,
      strokeWidth: currentStrokeWidth,
    );
  }

  void updateDrawing(Offset position) {
    if (_isDrawing && _currentStroke != null) {
      _currentStroke!.points.add(position);
    }
  }

  PolylineStroke? endDrawing() {
    if (_isDrawing && _currentStroke != null) {
      final completedStroke = _currentStroke;
      _currentStroke = null;
      _isDrawing = false;
      return completedStroke;
    }
    return null;
  }

  void setColor(Color color) {
    currentColor = color;
  }

  void setStrokeWidth(double width) {
    currentStrokeWidth = width;
  }

  @override
  void drawActiveStroke(Canvas canvas) {
    if (_currentStroke != null) {
      _currentStroke!.draw(canvas);
    }
  }
}
