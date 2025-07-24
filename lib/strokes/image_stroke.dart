import 'dart:typed_data';
import 'dart:ui' as ui;
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:memoria/strokes/generic_stroke.dart';

class ImageStroke extends Stroke {
  final int? strokeId;
  final int? imageId;
  final Offset position;
  final double width; // Original image width
  final double height; // Original image height
  final double scaleX; // Scale multiplier for width
  final double scaleY; // Scale multiplier for height
  final double rotation; // in radians
  final Uint8List imageData;
  ui.Image? _cachedImage;
  bool _isLoading = false;
  VoidCallback? _onImageLoaded;
  bool isSelected = false;

  ImageStroke({
    this.strokeId,
    this.imageId,
    required this.position,
    required this.width,
    required this.height,
    this.scaleX = 1.0,
    this.scaleY = 1.0,
    this.rotation = 0.0,
    required this.imageData,
    VoidCallback? onImageLoaded,
    this.isSelected = false,
    Matrix4? transformationMatrix,
  }) : _onImageLoaded = onImageLoaded, super(transformationMatrix: transformationMatrix);

  // Get the actual rendered width and height
  double get renderedWidth => width * scaleX;
  double get renderedHeight => height * scaleY;

  Future<ui.Image> _loadImage() async {
    if (_cachedImage != null) return _cachedImage!;
    if (_isLoading) {
      // If already loading, wait a bit and check again
      await Future.delayed(const Duration(milliseconds: 10));
      return _cachedImage ?? await _loadImage();
    }

    _isLoading = true;
    try {
      final codec = await ui.instantiateImageCodec(imageData);
      final frame = await codec.getNextFrame();
      _cachedImage = frame.image;
      _isLoading = false;

      // Notify that image is loaded
      if (_onImageLoaded != null) {
        _onImageLoaded!();
      }

      return _cachedImage!;
    } catch (e) {
      _isLoading = false;
      rethrow;
    }
  }

  @override
  void draw(Canvas canvas) {
    canvas.save();

    // Apply transformation matrix if it exists
    if (transformationMatrix != null) {
      canvas.transform(transformationMatrix!.storage);
    } else {
      // Fallback to old rotation method for backwards compatibility
      final center = Offset(position.dx + renderedWidth / 2, position.dy + renderedHeight / 2);
      canvas.translate(center.dx, center.dy);
      canvas.rotate(rotation);
      canvas.translate(-center.dx, -center.dy);
    }

    if (_cachedImage != null) {
      // Image is loaded, draw it
      final srcRect = Rect.fromLTWH(0, 0, _cachedImage!.width.toDouble(), _cachedImage!.height.toDouble());
      final dstRect = Rect.fromLTWH(position.dx, position.dy, renderedWidth, renderedHeight);
      canvas.drawImageRect(_cachedImage!, srcRect, dstRect, Paint());
    } else {
      // Ensure image loading starts if not already loaded or loading
      ensureImageLoaded();

      // Draw a placeholder rectangle
      final paint = Paint()
        ..color = Colors.grey.withOpacity(0.3)
        ..style = PaintingStyle.fill;
      final borderPaint = Paint()
        ..color = Colors.grey
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0;

      final rect = Rect.fromLTWH(position.dx, position.dy, renderedWidth, renderedHeight);
      canvas.drawRect(rect, paint);
      canvas.drawRect(rect, borderPaint);

      // Draw loading icon
      final iconSize = (renderedWidth < renderedHeight ? renderedWidth : renderedHeight) * 0.3;
      final clampedIconSize = iconSize < 16.0 ? 16.0 : (iconSize > 48.0 ? 48.0 : iconSize);
      final iconRect = Rect.fromCenter(
        center: rect.center,
        width: clampedIconSize,
        height: clampedIconSize,
      );

      final iconPaint = Paint()
        ..color = Colors.grey
        ..style = PaintingStyle.fill;

      // Draw a simple image icon placeholder
      canvas.drawRect(iconRect, iconPaint);
    }

    // Draw selection handles if selected
    if (isSelected) {
      _drawSelectionHandles(canvas);
    }

    canvas.restore();
  }

  void _drawSelectionHandles(Canvas canvas) {
    final handlePaint = Paint()
      ..color = Colors.blue
      ..style = PaintingStyle.fill;

    final borderPaint = Paint()
      ..color = Colors.blue
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;

    final rect = Rect.fromLTWH(position.dx, position.dy, renderedWidth, renderedHeight);

    // Draw selection border
    canvas.drawRect(rect, borderPaint);

    const handleSize = 8.0;
    final handles = _getHandlePositions();

    // Draw corner handles (resize)
    for (final handle in handles['resize']!) {
      canvas.drawCircle(handle, handleSize / 2, handlePaint);
      canvas.drawCircle(handle, handleSize / 2, Paint()..color = Colors.white..style = PaintingStyle.stroke..strokeWidth = 1);
    }

    // Draw rotation handle
    final rotationHandle = handles['rotate']!.first;
    canvas.drawCircle(rotationHandle, handleSize / 2, Paint()..color = Colors.green..style = PaintingStyle.fill);
    canvas.drawCircle(rotationHandle, handleSize / 2, Paint()..color = Colors.white..style = PaintingStyle.stroke..strokeWidth = 1);

    // Draw line from top center to rotation handle
    final topCenter = Offset(rect.center.dx, rect.top);
    canvas.drawLine(topCenter, rotationHandle, Paint()..color = Colors.green..strokeWidth = 2);
  }

  Map<String, List<Offset>> _getHandlePositions() {
    final rect = Rect.fromLTWH(position.dx, position.dy, renderedWidth, renderedHeight);
    const rotationHandleOffset = 20.0;

    return {
      'resize': [
        rect.topLeft,
        rect.topRight,
        rect.bottomLeft,
        rect.bottomRight,
        Offset(rect.center.dx, rect.top), // top center
        Offset(rect.center.dx, rect.bottom), // bottom center
        Offset(rect.left, rect.center.dy), // left center
        Offset(rect.right, rect.center.dy), // right center
      ],
      'rotate': [
        Offset(rect.center.dx, rect.top - rotationHandleOffset), // rotation handle above
      ],
    };
  }

  // Get bounding box for spatial queries
  Rect getBoundingBox() {
    return Rect.fromLTWH(position.dx, position.dy, renderedWidth, renderedHeight);
  }

  // Hit test for image selection
  bool hitTest(Offset point) {
    final rect = getBoundingBox();
    if (rotation == 0.0) {
      return rect.contains(point);
    } else {
      // For rotated images, transform the point to image space
      final center = rect.center;
      final translatedPoint = point - center;
      final rotatedPoint = Offset(
        translatedPoint.dx * math.cos(-rotation) - translatedPoint.dy * math.sin(-rotation),
        translatedPoint.dx * math.sin(-rotation) + translatedPoint.dy * math.cos(-rotation),
      ) + center;
      return rect.contains(rotatedPoint);
    }
  }

  // Hit test for handles
  String? hitTestHandle(Offset point) {
    if (!isSelected) return null;

    const handleRadius = 12.0; // Slightly larger for easier touch
    final handles = _getHandlePositions();

    // Check rotation handle first
    for (final handle in handles['rotate']!) {
      if ((point - handle).distance <= handleRadius) {
        return 'rotate';
      }
    }

    // Check resize handles
    final resizeHandles = handles['resize']!;
    for (int i = 0; i < resizeHandles.length; i++) {
      if ((point - resizeHandles[i]).distance <= handleRadius) {
        return 'resize_$i'; // resize_0 = top-left, resize_1 = top-right, etc.
      }
    }

    return null;
  }

  // Create a transformed copy of this image stroke
  ImageStroke withTransform({
    Offset? newPosition,
    double? newScaleX,
    double? newScaleY,
    double? newRotation,
    bool? newIsSelected,
  }) {
    return ImageStroke(
      strokeId: strokeId,
      imageId: imageId,
      position: newPosition ?? position,
      width: width,
      height: height,
      scaleX: newScaleX ?? scaleX,
      scaleY: newScaleY ?? scaleY,
      rotation: newRotation ?? rotation,
      imageData: imageData,
      onImageLoaded: _onImageLoaded,
      isSelected: newIsSelected ?? isSelected,
    ).._cachedImage = _cachedImage; // Preserve cached image
  }

  // Pre-load the image
  Future<void> preload() async {
    await _loadImage();
  }

  // Set callback for when image is loaded
  void setOnImageLoadedCallback(VoidCallback? callback) {
    _onImageLoaded = callback;
  }

  // Trigger image loading if not already loaded
  void ensureImageLoaded() {
    if (_cachedImage == null && !_isLoading) {
      _loadImage().catchError((e) {
        print('Error loading image: $e');
        return Future<ui.Image>.error(e);
      });
    }
  }

  // Check if image is loaded
  bool get isImageLoaded => _cachedImage != null;

  // Get the aspect ratio of the loaded image
  double? get aspectRatio {
    if (_cachedImage != null) {
      return _cachedImage!.width / _cachedImage!.height;
    }
    return null;
  }

  // Create a new ImageStroke with corrected dimensions based on aspect ratio
  ImageStroke withAspectRatio(double maxWidth, double maxHeight) {
    return ImageStroke(
      position: position,
      width: maxWidth,
      height: maxHeight,
      scaleX: scaleX,
      scaleY: scaleY,
      rotation: rotation,
      imageData: imageData,
      onImageLoaded: _onImageLoaded,
      isSelected: isSelected,
    );
  }

  // Add a factory method to create an ImageStroke from a database map
  factory ImageStroke.fromMap(Map<String, dynamic> map) {
    return ImageStroke(
      imageId: map['imageId'],
      position: Offset(0, 0), // Position will be set from stroke record
      width: map['width'],
      height: map['height'],
      imageData: map['imageData'],
    );
  }

  // Add isErased property
  bool get isErased => imageData.isEmpty;
}
