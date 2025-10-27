
import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart' hide Matrix4;
import 'package:flutter/rendering.dart' hide Matrix4;
import 'package:memoria/ctx.dart';
import 'package:memoria/strokes/generic_stroke.dart';
import 'package:memoria/strokes/stroke.dart';
import 'package:memoria/tools/transform.dart';
import 'package:vector_math/vector_math_64.dart' hide Colors;

/* This is my like selection container */

class SelectionStroke extends BaseStroke with GenericStrokeState {
  final List<BaseStroke> members;
  final Context ctx;
  
  // Store initial transformation matrices to apply deltas correctly
  final Map<String, Matrix4> _initialMemberTransforms = {};

  @override
  final bool isTransient = true;

  @override
  void draw(Canvas canvas, Size size) {}

  @override
  final String strokeType = "<DEV-GROUP-STROKE>";


  SelectionStroke({ required this.ctx, super.sid, Rect size = Rect.zero, Matrix4? tmat, this.members = const [] }) : super(Rect.zero) {
    transformationMatrix = tmat ?? Matrix4.identity();
    // Store initial transformations of all members
    for (final member in members) {
      _initialMemberTransforms[member.sid] = member.transformationMatrix.clone();
    }
    _calculateBoundingBox();
  }

  void lock() {
    for (final member in members) {
      ctx.strokes.lockedStrokes.add(member.sid);
    }
  }


  static Future<SelectionStroke> fromCopyData(Context ctx, Map<String, dynamic> copyData, Offset cursorPosition) async {
    final members = await Future.wait((copyData['members'] as List).map((sid) async {
      return ctx.strokes.getStrokeById(sid)?.clone();
    }));

    final nonNullMembers = members.where((s) => s != null).cast<BaseStroke>().toList();

    if (nonNullMembers.isEmpty) {
      return SelectionStroke(ctx: ctx);
    }

    // Calculate the bounding box of the strokes to paste
    final strokesBoundingBox = nonNullMembers
        .map((s) => s.visualBoundingBox)
        .reduce((a, b) => a.expandToInclude(b));

    // Calculate the offset to move the strokes to the cursor position
    final offset = cursorPosition - strokesBoundingBox.center;

    for (var member in nonNullMembers) {
      final newTmat = Matrix4.translationValues(offset.dx, offset.dy, 0) * member.transformationMatrix;
      member.applyTransformationMatrix(ctx, newTmat);
      ctx.strokes.finalizeAndInsertStroke(member);
    }

    final gs = SelectionStroke(ctx: ctx, members: nonNullMembers);

    ctx.toolbelt.selectedTool = ctx.toolbelt.tools.firstWhere((t) => t.toolName == 'Transform');
    (ctx.toolbelt.selectedTool as TransformTool).selectedStroke = gs;
    ctx.strokes.forScaffoldUpdate();
    return gs;
  }

  Future<Uint8List> getAsCopyData(Context ctx) async {
    final data = {
      '__FROM__': 'memoria',
      'data_type': 'group_stroke_copy',
      'members': members.map((m) => m.sid).toList(),
    };
    final asJson = jsonEncode(data);
    print(asJson);
    return utf8.encode(asJson);
  }

  Future<Uint8List> getAsImage(Context ctx) async {

    final canvasToScreen = Matrix4.inverted(
      Matrix4.identity()
        ..translate(ctx.offset.dx, ctx.offset.dy)
        ..scale(ctx.scale, ctx.scale)
        ..translate(boundingBox.topLeft.dx, boundingBox.topLeft.dy)
    );

    final bounds = Rect.fromLTWH(
      0, 0,
      boundingBox.width,
      boundingBox.height
    );

    final layer = OffsetLayer();
    final paintingCtx = PaintingContext(layer, bounds);

    final paint = Paint()..color = Colors.white;
    paintingCtx.canvas.drawRect(bounds, paint);


    final initialScale = ctx.scale;
    final initialOffset = ctx.offset;
    ctx.strokes.drawWhiteList = members.map((e) => e.sid).toList();

    paintingCtx.pushTransform(true, Offset.zero, canvasToScreen, (tmat, offset) {
      ctx.renderRenderCanvas?.paint(tmat, Offset.zero);
    });

    ctx.strokes.drawWhiteList.clear();

    ctx.scale = initialScale;
    ctx.offset = initialOffset;

    final pic =  await layer.toImage(bounds, pixelRatio: 1.0);
    final byteData = await pic.toByteData(format: ui.ImageByteFormat.png);
    return byteData!.buffer.asUint8List();
  }

  void addMember(BaseStroke member) {
    members.add(member);
    // Store the initial transformation for the new member
    _initialMemberTransforms[member.sid] = member.transformationMatrix.clone();
    _calculateBoundingBox();
  }

  void _calculateBoundingBox() {
    if (members.isEmpty) {
      boundingBox = Rect.zero;
      return;
    }

    double left = double.infinity, top = double.infinity, right = double.negativeInfinity, bottom = double.negativeInfinity;

    for (final member in members) {
      final vbb = member.visualBoundingBox;
      if (vbb.left < left) left = vbb.left;
      if (vbb.top < top) top = vbb.top;
      if (vbb.right > right) right = vbb.right;
      if (vbb.bottom > bottom) bottom = vbb.bottom;
    }

    boundingBox = Rect.fromLTRB(left, top, right, bottom);
  }

  @override
  set transformationMatrix(Matrix4 mat) {
    // Apply the transformation relative to initial member states
    // This prevents compounding transformations
    for (final member in members) {
      final initialTransform = _initialMemberTransforms[member.sid];
      if (initialTransform != null) {
        // Apply the selection's transformation to the member's initial transformation
        final tmat = mat * initialTransform;
        member.applyTransformationMatrix(ctx, tmat);
      }
    }
    _calculateBoundingBox();
  }

  @override
  Future<String> getJSONInnerState() async {
    throw Exception("Group is a transient widget, is not meant to be stored");
  }

  static Future<dynamic> fromJSONInnerState(String sid, Rect bb, Matrix4 tmat, String json) async {
    throw Exception("Group is a transient widget, is not meant to be stored");
  }

  @override
  FromJSONInnerStateFn? get fromJSONInnerStateFn => SelectionStroke.fromJSONInnerState;
}