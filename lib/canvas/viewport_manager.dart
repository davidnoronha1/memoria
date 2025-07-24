import 'package:flutter/material.dart';

class ViewportManager {
  static const double _viewportBuffer = 500.0; // Extra buffer around viewport
  
  Rect? _loadedDataBounds;
  
  // Get current viewport bounds in canvas coordinates
  Rect getCurrentViewport(TransformationController transformationController, BuildContext context) {
    final matrix = transformationController.value;
    final inverseMatrix = Matrix4.inverted(matrix);
    
    // Get the render box to get the actual canvas size
    final RenderBox? renderBox = context.findRenderObject() as RenderBox?;
    final size = renderBox?.size ?? MediaQuery.of(context).size;
    
    // Get viewport bounds with buffer
    final viewportTopLeft = MatrixUtils.transformPoint(inverseMatrix, Offset.zero);
    final viewportBottomRight = MatrixUtils.transformPoint(inverseMatrix, Offset(size.width, size.height));
    
    return Rect.fromLTRB(
      viewportTopLeft.dx - _viewportBuffer,
      viewportTopLeft.dy - _viewportBuffer,
      viewportBottomRight.dx + _viewportBuffer,
      viewportBottomRight.dy + _viewportBuffer,
    );
  }

  // Check if current viewport is significantly outside loaded data bounds
  bool needsDataReload(TransformationController transformationController, BuildContext context) {
    if (_loadedDataBounds == null) return true;
    
    final currentViewport = getCurrentViewport(transformationController, context);
    
    // Check if viewport extends beyond loaded bounds
    return !_loadedDataBounds!.contains(currentViewport.topLeft) ||
           !_loadedDataBounds!.contains(currentViewport.bottomRight);
  }

  // Update the loaded data bounds
  void updateLoadedDataBounds(Rect bounds) {
    _loadedDataBounds = bounds;
  }

  // Force reload from database on next viewport change
  void forceReload() {
    _loadedDataBounds = null;
  }

  // Convert global position to canvas coordinates
  Offset globalToCanvasPosition(Offset globalPosition, TransformationController transformationController) {
    final matrix = transformationController.value;
    final inverseMatrix = Matrix4.inverted(matrix);
    return MatrixUtils.transformPoint(inverseMatrix, globalPosition);
  }
}
