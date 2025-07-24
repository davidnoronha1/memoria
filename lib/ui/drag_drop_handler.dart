import 'package:flutter/material.dart';
import 'dart:ui' as ui;
import 'package:desktop_drop/desktop_drop.dart';
import 'package:memoria/strokes/image_stroke.dart';

class DragDropHandler extends StatefulWidget {
  final Widget child;
  final Function(ImageStroke) onImageDropped;
  final Matrix4 transformationMatrix;

  const DragDropHandler({
    super.key,
    required this.child,
    required this.onImageDropped,
    required this.transformationMatrix,
  });

  @override
  State<DragDropHandler> createState() => _DragDropHandlerState();
}

class _DragDropHandlerState extends State<DragDropHandler> {
  bool _isDragging = false;

  @override
  Widget build(BuildContext context) {
    return DropTarget(
      onDragEntered: (details) {
        setState(() {
          _isDragging = true;
        });
      },
      onDragExited: (details) {
        setState(() {
          _isDragging = false;
        });
      },
      onDragDone: (details) async {
        setState(() {
          _isDragging = false;
        });

        for (final file in details.files) {
          // Check if it's an image file
          if (file.path.toLowerCase().endsWith('.png') ||
              file.path.toLowerCase().endsWith('.jpg') ||
              file.path.toLowerCase().endsWith('.jpeg') ||
              file.path.toLowerCase().endsWith('.gif') ||
              file.path.toLowerCase().endsWith('.bmp') ||
              file.path.toLowerCase().endsWith('.webp')) {
            
            try {
              // Read the file as bytes
              final bytes = await file.readAsBytes();
              
              // Get the drop position and convert it to canvas coordinates
              final globalPosition = details.localPosition;
              final canvasPosition = _globalToCanvasPosition(globalPosition);
              
              // Decode image to get actual dimensions
              final codec = await ui.instantiateImageCodec(bytes);
              final frame = await codec.getNextFrame();
              final image = frame.image;
              
              // Calculate size maintaining aspect ratio, max 300px on larger side
              final maxSize = 300.0;
              double width = image.width.toDouble();
              double height = image.height.toDouble();
              
              if (width > height) {
                if (width > maxSize) {
                  height = height * (maxSize / width);
                  width = maxSize;
                }
              } else {
                if (height > maxSize) {
                  width = width * (maxSize / height);
                  height = maxSize;
                }
              }
              
              // Create image stroke with proper dimensions
              final imageStroke = ImageStroke(
                position: canvasPosition,
                width: width,
                height: height,
                imageData: bytes,
              );
              
              image.dispose(); // Clean up the decoded image
              widget.onImageDropped(imageStroke);
            } catch (e) {
              print('Error loading image: $e');
              // Show error to user
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Error loading image: $e')),
                );
              }
            }
          }
        }
      },
      child: Stack(
        children: [
          widget.child,
          if (_isDragging)
            Container(
              color: Colors.blue.withOpacity(0.2),
              child: const Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.image,
                      size: 64,
                      color: Colors.blue,
                    ),
                    SizedBox(height: 16),
                    Text(
                      'Drop image here',
                      style: TextStyle(
                        fontSize: 24,
                        color: Colors.blue,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Offset _globalToCanvasPosition(Offset globalPosition) {
    final inverseMatrix = Matrix4.inverted(widget.transformationMatrix);
    return MatrixUtils.transformPoint(inverseMatrix, globalPosition);
  }
}
