import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:memoria/strokes/generic_stroke.dart';
import 'package:memoria/tools/pen_tool.dart';
import 'package:memoria/tools/eraser_tool.dart';
import 'package:memoria/tools/transform_tool.dart';
import 'package:memoria/tools/generic_tool.dart';
import 'package:memoria/ui/app_bar.dart';
import 'package:memoria/canvas/viewport_manager.dart';
import 'package:memoria/canvas/stroke_manager.dart';
import 'package:memoria/canvas/canvas_interaction_handler.dart';
import 'package:memoria/canvas/data_loader.dart';
import 'package:memoria/ui/drag_drop_handler.dart';

class DrawingCanvas extends StatefulWidget {
  const DrawingCanvas({super.key});

  @override
  State<DrawingCanvas> createState() => _DrawingCanvasState();
}

class _DrawingCanvasState extends State<DrawingCanvas> {
  late PenTool _penTool;
  late EraserTool _eraserTool;
  late TransformTool _transformTool;
  late List<Tool> _tools;
  int _strokeCount = 0;
  final TransformationController _transformationController = TransformationController();
  final FocusNode _focusNode = FocusNode();

  // Extracted services
  late ViewportManager _viewportManager;
  late StrokeManager _strokeManager;
  late CanvasInteractionHandler _interactionHandler;
  late DataLoader _dataLoader;

  @override
  void initState() {
    super.initState();
    _penTool = PenTool(
      currentColor: Colors.black,
      currentStrokeWidth: 3.0,
    );
    _eraserTool = EraserTool(
      currentStrokeWidth: 3.0,
    );
    _transformTool = TransformTool();
    _tools = [_penTool, _eraserTool, _transformTool];

    // Initialize extracted services
    _viewportManager = ViewportManager();
    _strokeManager = StrokeManager();
    _interactionHandler = CanvasInteractionHandler(
      penTool: _penTool,
      eraserTool: _eraserTool,
      transformTool: _transformTool,
      strokeManager: _strokeManager,
      viewportManager: _viewportManager,
      transformationController: _transformationController,
      onStateChanged: _onStateChanged,
      onStrokeCountChanged: _updateStrokeCount,
    );
    _dataLoader = DataLoader(
      strokeManager: _strokeManager,
      viewportManager: _viewportManager,
      onStateChanged: () => setState(() {}),
      onStrokeCountChanged: (count) => setState(() => _strokeCount = count),
    );

    _dataLoader.loadAllStrokesFromDatabase();
  }

  void _onStateChanged() {
    setState(() {});
  }

  void _updateStrokeCount(int count) {
    setState(() {
      _strokeCount = count;
    });
  }

  @override
  void dispose() {
    // Sync any remaining local strokes before disposing
    _dataLoader.syncLocalStrokes();
    _focusNode.dispose();
    super.dispose();
  }

  void _handlePointerDown(PointerDownEvent event) {
    _interactionHandler.handlePointerDown(event, context);
  }

  void _handlePointerMove(PointerMoveEvent event) {
    _interactionHandler.handlePointerMove(event, context);
  }

  void _handlePointerUp(PointerUpEvent event) async {
    if (!mounted) return;
    await _interactionHandler.handlePointerUp(event, context);
    // Check if we need to reload visible strokes after panning
    if (mounted && _interactionHandler.isPanning) {
      _dataLoader.loadVisibleStrokes(_transformationController, context);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: DrawingAppBar(
        strokeCount: _strokeCount,
        selectedTool: _interactionHandler.selectedTool,
        penTool: _penTool,
        eraserTool: _eraserTool,
        onToolSwitch: () {
          setState(() {
            ToolType newTool;
            switch (_interactionHandler.selectedTool) {
              case ToolType.pen:
                newTool = ToolType.eraser;
                break;
              case ToolType.eraser:
                newTool = ToolType.transform;
                break;
              case ToolType.transform:
                newTool = ToolType.pen;
                break;
            }
            _interactionHandler.setSelectedTool(newTool);
            
            // Clear transform selection when switching away from transform tool
            if (_interactionHandler.selectedTool != ToolType.transform) {
              _transformTool.clearSelection();
            }
          });
        },
        onColorSelected: (color) {
          setState(() {
            _penTool.setColor(color);
          });
        },
        onStrokeWidthSelected: (width) {
          setState(() {
            _penTool.setStrokeWidth(width);
            _eraserTool.setStrokeWidth(width);
          });
        },
        onClearDatabase: () => _dataLoader.clearDatabase(),
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          return Listener(
            onPointerDown: _handlePointerDown,
            onPointerMove: _handlePointerMove,
            onPointerUp: _handlePointerUp,
            child: DragDropHandler(
              transformationMatrix: _transformationController.value,
              onImageDropped: (imageStroke) {
                _interactionHandler.handleImageDrop(imageStroke, context);
              },
              child: InteractiveViewer(
                    transformationController: _transformationController,
                    boundaryMargin: const EdgeInsets.all(double.infinity),
                    minScale: 0.1,
                    maxScale: 10.0,
                    panEnabled: false,
                    scaleEnabled: true,
                    onInteractionUpdate: (details) {
                      // Only reload if viewport has changed significantly
                      if (_viewportManager.needsDataReload(_transformationController, context)) {
                        _dataLoader.loadVisibleStrokes(_transformationController, context);
                      }
                    },
                    child: Container(
                      width: double.infinity,
                      height: double.infinity,
                      color: const Color(0xFFF5F5F5), // Light canvas background
                      child: CustomPaint(
                        painter: _CanvasPainter(
                          _strokeManager.allStrokes, 
                          _tools, 
                          _transformTool,
                          _transformationController.value,
                        ),
                        size: Size.infinite,
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        );
  }
}

class _CanvasPainter extends CustomPainter {
  final List<Stroke> strokes;
  final List<Tool> tools;
  final TransformTool? transformTool;
  final Matrix4? viewportTransform;

  _CanvasPainter(this.strokes, this.tools, this.transformTool, [this.viewportTransform]);

  @override
  void paint(Canvas canvas, Size size) {
    // Draw all completed strokes
    for (final stroke in strokes) {
      stroke.draw(canvas);
    }

    // Let each tool draw its active stroke
    for (final tool in tools) {
      tool.drawActiveStroke(canvas);
    }

    // Draw transform UI if transform tool is active
    if (transformTool != null) {
      transformTool!.drawTransformUI(canvas, viewportTransform);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
