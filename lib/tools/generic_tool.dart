import 'dart:ui';

class Tool {
  final String name;
  final String iconPath;

  Tool({required this.name, required this.iconPath});

  void use() {
    // Implement the logic for using the tool
    throw UnimplementedError('use() must be implemented by subclasses');
  }

  void drawActiveStroke(Canvas canvas) {
    // Override this method in subclasses to draw their active stroke
    // Default implementation does nothing
  }
}