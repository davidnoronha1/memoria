import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/widgets.dart';
import 'package:memoria/strokes/generic_stroke.dart';
import 'package:memoria/strokes/widget_stroke.dart';
import 'package:memoria/utils/bin.dart';

class TextWidgetStroke extends WidgetStroke with GenericStrokeState {
  String text;

  TextWidgetStroke(this.text, Offset position, { Offset size = const Offset(100, 100), String? sid }) : super(
    TextButton(
      style: ButtonStyle(
        foregroundColor: MaterialStateProperty.all<Color>(Colors.white),
        backgroundColor: MaterialStateProperty.all<Color>(Colors.blue),
      ),
      child: Text(''),
      onPressed: () {},
    ), 
    Rect.fromLTWH(position.dx, position.dy, size.dx, size.dy), 
    sid: sid
  ) {
    // this.cre
  }

  @override
  Widget get innerWidget {
    return _TextWidgetStrokeWidget(this);
  }

  @override
  Future<String> getJSONInnerState() async {
    return jsonEncode({ 'text': text });
  }

  static Future<dynamic> fromJSONInnerState(String sid, Rect bb, Matrix4 tmat, String json) async {
    final data = jsonDecode(json);
    final text = data['text'] as String;
    return TextWidgetStroke(text, bb.topLeft, size: Offset(bb.width, bb.height), sid: sid);
  }

  static Future<dynamic> fromDbRecord(Map<String, dynamic> input) async {
    // assert(fromJSONInnerStateFn != null, 'fromJSONInnerStateFn must be set for GenericStrokeState subclasses (for ${this.runtimeType})');
    return await fromJSONInnerState(input['SID'],
     BinaryUtils.rectFromBlob(input['BOUNDING_BOX']), BinaryUtils.matrixFromBlob(input['TRANSFORMATION_MATRIX']), input['WIDGET_STATE']);
    // this.crea
  }

  @override
  final String strokeType = "TEXT_WIDGET";

  @override
  FromJSONInnerStateFn get fromJSONInnerStateFn => fromJSONInnerState;
}

class _TextWidgetStrokeWidget extends StatefulWidget {
  final TextWidgetStroke stroke;

  const _TextWidgetStrokeWidget(this.stroke);

  @override
  _TextWidgetStrokeState createState() => _TextWidgetStrokeState();
}

class _TextWidgetStrokeState extends State<_TextWidgetStrokeWidget> {
  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => _editText(context),
      child: Text(
        widget.stroke.text,
        style: const TextStyle(
          color: Colors.black,
          fontSize: 16,
        ),
      ),
    );
  }

  void _editText(BuildContext context) {
    final textController = TextEditingController(text: widget.stroke.text);
    
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Edit Text'),
          content: TextField(
            controller: textController,
            decoration: const InputDecoration(
              hintText: 'Enter text...',
            ),
            autofocus: true,
            maxLines: null,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () {
                setState(() {
                  widget.stroke.text = textController.text;
                });
                Navigator.of(context).pop();
              },
              child: const Text('Save'),
            ),
          ],
        );
      },
    );
  }
}