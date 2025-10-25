import 'package:flutter/material.dart';
import 'package:memoria/ctx.dart';
import 'package:memoria/strokes/text_widget_stroke.dart';
import 'package:memoria/tools/tool.dart';
import 'package:memoria/strokes/image.dart';
import 'package:file_picker/file_picker.dart';

enum ObjectType { Image, Text, Shape, Audio, Video }

class AddObjectToolWidget extends StatefulWidget {
  final AddObjectTool tool;
  final Context ctx;

  const AddObjectToolWidget({Key? key, required this.tool, required this.ctx}) : super(key: key);

  @override
  _AddObjectToolWidgetState createState() => _AddObjectToolWidgetState();
}

class _AddObjectToolWidgetState extends State<AddObjectToolWidget> {
  @override
  Widget build(BuildContext context) {

    final items = ObjectType.values
        .map((type) => type.toString().split('.').last)
        .toList();
    final currentSelectedObject = widget.tool.selectedObjectType?.name ?? ObjectType.values.first.name;
    return Row(
      children: [
        IconButton(
          icon: Icon(Icons.add_box),
          tooltip: 'Select Add Object Tool',
          onPressed: () {
            widget.ctx.toolbelt.selectedTool = widget.tool;
          },
        ),
        DropdownButton<String>(
          hint: Text('Select an object to add'),
          value: currentSelectedObject,
          items: items.map((item) {
            return DropdownMenuItem<String>(value: item, child: Text(item));
          }).toList(),
          onChanged: (selected) {
            if (selected != null) {
              setState(() {
                widget.tool.selectedObjectType = ObjectType.values.firstWhere(
                  (type) => type.toString().split('.').last == selected,
                );
              });
            }
          },
        ),
      ],
    );
  }
}

class AddObjectTool extends Tool {
  ObjectType selectedObjectType = ObjectType.Image;

  @override
  String get toolName => "Add Object";

  @override
  Widget getToolButton(Context ctx) {
    return AddObjectToolWidget(tool: this, ctx: ctx);
  }

  @override
  Future<void> onPanStart(
    Context ctx,
    Offset position,
    CanvasOffset canvasPos,
  ) async {
    // Handle the start of adding an object
    if (selectedObjectType != null) {
      // Logic to initiate adding the selected object type
      switch (selectedObjectType!) {
        case ObjectType.Image:
          final pickedFiles = await FilePicker.platform.pickFiles(
            type: FileType.image,
          );
          if (pickedFiles == null) return;
          for (final file in pickedFiles.xFiles) {
            await ImageStroke.createImageStroke(ctx, canvasPos, file);
          }
          break;
        case ObjectType.Text:
          ctx.strokes.finalizeAndInsertStroke(
            TextWidgetStroke("Text", canvasPos),
          );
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
