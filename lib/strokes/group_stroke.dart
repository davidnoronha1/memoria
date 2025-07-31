import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:memoria/ctx.dart';
import 'package:memoria/strokes/generic_stroke.dart';
import 'package:memoria/strokes/stroke.dart';

class GroupStroke extends BaseStroke with GenericStrokeState {
  final List<BaseStroke> members;
  final Context ctx;

  @override
  final bool isTransient = true;

  @override
  void draw(Canvas canvas, Size size) {}

  @override
  final String strokeType = "<DEV-GROUP-STROKE>";


  GroupStroke({ required this.ctx, super.sid, Rect size = Rect.zero, Matrix4? tmat, this.members = const [] }) : super(Rect.zero) {
    transformationMatrix = tmat ?? Matrix4.identity();
    _calculateBoundingBox();
  }

  void addMember(BaseStroke member) {
    members.add(member);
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
    for (final member in members) {
      final tmat = mat * member.transformationMatrix;
      member.applyTransformationMatrix(ctx, tmat);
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
  FromJSONInnerStateFn? get fromJSONInnerStateFn => GroupStroke.fromJSONInnerState;
}