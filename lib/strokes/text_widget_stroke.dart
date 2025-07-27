import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/widgets.dart';
import 'package:memoria/strokes/generic_stroke.dart';
import 'package:memoria/strokes/widget_stroke.dart';
import 'package:memoria/utils/bin.dart';

class TextWidgetStroke extends WidgetStroke with GenericStrokeState {
  final String text;

  TextWidgetStroke(this.text, Offset position, { Offset size = const Offset(100, 100), String? sid }) : super(TextButton(style: ButtonStyle(
    foregroundColor: MaterialStateProperty.all<Color>(Colors.white),
    backgroundColor: MaterialStateProperty.all<Color>(Colors.blue),
  ),child: Text(text), onPressed: () {},), Rect.fromLTWH(position.dx, position.dy, size.dx, size.dy), sid: sid);

  @override
  Future<String> getJSONInnerState() async {
    return jsonEncode({ 'text': text });
  }

  static Future<dynamic> fromJSONInnerState(String sid, Rect bb, Matrix4 tmat, String json) async {
    final data = jsonDecode(json);
    final text = data['text'] as String;
    return TextWidgetStroke(text, bb.topLeft, size: Offset(bb.width, bb.height), sid: sid);
  }

  @override
  final String strokeType = "TEXT_WIDGET";

  @override
  FromJSONInnerStateFn get fromJSONInnerStateFn => fromJSONInnerState;
}