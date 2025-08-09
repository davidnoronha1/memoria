import 'package:flutter/material.dart';
import 'package:memoria/ctx.dart';
import 'package:memoria/strokes/text_widget_stroke.dart';
import 'package:memoria/tools/tool.dart';

enum ObjectType {
  Image,
  Text,
  Shape,
  Audio,
  Video
}

class AddObjectTool extends Tool {
  ObjectType? selectedObjectType;

  @override
  String get toolName => "Add Object";

  @override
  Widget getToolButton(Context ctx) {
    final items = ObjectType.values.map((type) => type.toString().split('.').last).toList();
    return Row(
      children: [
      IconButton(
        icon: Icon(Icons.add_box),
        tooltip: 'Select Add Object Tool',
        onPressed: () {
        ctx.selectedTool = this;
        },
      ),
      DropdownButton<String>(
        hint: Text('Select an object to add'),
        value: selectedObjectType?.toString().split('.').last,
        items: items.map((item) {
        return DropdownMenuItem<String>(
          value: item,
          child: Text(item),
        );
        }).toList(),
        onChanged: (selected) {
        if (selected != null) {
          selectedObjectType = ObjectType.values.firstWhere(
            (type) => type.toString().split('.').last == selected);
        }
        // Handle selection logic here
        },
      ),
      ],
    );
  }

  @override
  void onPanStart(Context ctx, Offset position, CanvasOffset canvasPos) {
    // Handle the start of adding an object
    if (selectedObjectType != null) {
      // Logic to initiate adding the selected object type
      switch (selectedObjectType!) {
        case ObjectType.Image:
          // Logic to add an image
          break;
        case ObjectType.Text:
          ctx.finalizeAndInsertStroke(TextWidgetStroke("Text", canvasPos));
          break;
        case ObjectType.Shape:
          // Logic to add a shape
          break;
        case ObjectType.Audio:
          // Logic to add audio
          break;
        case ObjectType.Video:
          // Logic to add video
          break;
      }
    }
  }
}