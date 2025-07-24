import 'package:flutter/material.dart';
import 'package:memoria/tools/pen_tool.dart';
import 'package:memoria/tools/eraser_tool.dart';
import 'package:memoria/database/database_service.dart';

enum ToolType { pen, eraser, transform }

class DrawingAppBar extends StatelessWidget implements PreferredSizeWidget {
  final int strokeCount;
  final ToolType selectedTool;
  final PenTool penTool;
  final EraserTool eraserTool;
  final VoidCallback onToolSwitch;
  final Function(Color) onColorSelected;
  final Function(double) onStrokeWidthSelected;
  final VoidCallback onClearDatabase;

  const DrawingAppBar({
    super.key,
    required this.strokeCount,
    required this.selectedTool,
    required this.penTool,
    required this.eraserTool,
    required this.onToolSwitch,
    required this.onColorSelected,
    required this.onStrokeWidthSelected,
    required this.onClearDatabase,
  });

  @override
  Widget build(BuildContext context) {
    return AppBar(
      title: Text('Drawing Canvas ($strokeCount strokes)'),
      actions: [
        // Tool switcher
        IconButton(
          icon: Icon(_getToolIcon()),
          tooltip: _getToolTooltip(),
          onPressed: onToolSwitch,
        ),
        // Color picker
        PopupMenuButton<Color>(
          icon: Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              color: penTool.currentColor,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.grey),
            ),
          ),
          onSelected: onColorSelected,
          itemBuilder: (context) => [
            Colors.black,
            Colors.red,
            Colors.blue,
            Colors.green,
            Colors.orange,
            Colors.purple,
            Colors.brown,
            Colors.pink,
          ].map((color) => PopupMenuItem(
            value: color,
            child: Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
              ),
            ),
          )).toList(),
        ),
        // Stroke width slider
        PopupMenuButton<double>(
          icon: const Icon(Icons.line_weight),
          onSelected: onStrokeWidthSelected,
          itemBuilder: (context) => [1.0, 2.0, 3.0, 5.0, 8.0, 12.0]
              .map((width) => PopupMenuItem(
                value: width,
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: width,
                      color: Colors.black,
                    ),
                    const SizedBox(width: 10),
                    Text('${width.toInt()}px'),
                  ],
                ),
              )).toList(),
        ),
        IconButton(
          icon: const Icon(Icons.clear),
          onPressed: onClearDatabase,
        ),
        // Workspace info button
        IconButton(
          icon: const Icon(Icons.info_outline),
          tooltip: 'Workspace Info',
          onPressed: () => _showWorkspaceInfo(context),
        ),
      ],
    );
  }

  void _showWorkspaceInfo(BuildContext context) async {
    final workspaceInfo = await DatabaseService.getWorkspaceInfo();
    final creationTime = await DatabaseService.getWorkspaceCreationTimeFormatted();
    
    if (context.mounted) {
      showDialog(
        context: context,
        builder: (BuildContext context) {
          return AlertDialog(
            title: const Text('Workspace Information'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Workspace: ${workspaceInfo?.name ?? 'Unknown'}'),
                const SizedBox(height: 8),
                Text('Created: $creationTime'),
                const SizedBox(height: 8),
                Text('Total Strokes: $strokeCount'),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Close'),
              ),
            ],
          );
        },
      );
    }
  }

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);
  
  IconData _getToolIcon() {
    switch (selectedTool) {
      case ToolType.pen:
        return Icons.edit;
      case ToolType.eraser:
        return Icons.auto_fix_off;
      case ToolType.transform:
        return Icons.transform;
    }
  }
  
  String _getToolTooltip() {
    switch (selectedTool) {
      case ToolType.pen:
        return 'Switch to Eraser';
      case ToolType.eraser:
        return 'Switch to Transform';
      case ToolType.transform:
        return 'Switch to Pen';
    }
  }
}
