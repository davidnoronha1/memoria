import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:memoria/ctx.dart';

class RenderCanvas extends MultiChildRenderObjectWidget {
  final Context ctx;
  RenderCanvas({
    super.key,
    required this.ctx,
    required super.children,
  }) {
    ctx.renderCanvas = this;
  }

  @override
  RenderRenderCanvas createRenderObject(BuildContext context) {
    return RenderRenderCanvas(ctx);
  }
}

class RenderCanvasParentData extends ContainerBoxParentData<RenderBox> {
  Context ctx = Context();
}

class RenderRenderCanvas extends RenderBox
    with ContainerRenderObjectMixin<RenderBox, RenderCanvasParentData> {
  final Context ctx;

  RenderRenderCanvas(this.ctx) {
    ctx.renderRenderCanvas = this;
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! RenderCanvasParentData) {
      child.parentData = RenderCanvasParentData();
    }
  }

  @override
  void performLayout() {
    size = constraints.biggest;
    int idx = 0;
    for (var child = firstChild; child != null; child = childAfter(child)) {
      
      final bb = ctx.getWidgetStrokeByIdx(idx).boundingBox;
      final box = bb.width > 0 && bb.height > 0
          ? BoxConstraints.tight(bb.size)
          : BoxConstraints.tight(Rect.fromLTWH(0, 0, 50, 50).size);

      child.layout(
        // limit children to a max height of 50
       box
      );
      idx++;
    }
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final canvas = context.canvas;
    strokePaint(canvas, size, offset);

    Matrix4 mat = Matrix4.identity()
      ..translate(offset.dx + ctx.offset.dx, offset.dy + ctx.offset.dy)
      ..scale(ctx.scale);

    context.pushTransform(true, Offset.zero, mat, (tdraw, offset) {
      _childrenPaint(tdraw, offset);
    });
  }

  @override
  bool hitTestSelf(Offset position) => true;

  @override
  void handleEvent(PointerEvent event, HitTestEntry entry) {
    markNeedsPaint();
  }

  void _childrenPaint(PaintingContext draw, Offset offset) {
    int idx = 0;
    for (var child = firstChild; child != null; child = childAfter(child)) {
      final stroke = ctx.getWidgetStrokeByIdx(idx);
      if (ctx.wantDrawStroke(stroke.sid)) {
        draw.paintChild(child, offset + stroke.boundingBox.topLeft);
      }
      idx++;
    }
  }

    @override
  bool hitTestChildren(BoxHitTestResult result, { required Offset position }) {
    if (ctx.isTransformToolActive || firstChild == null) {
      return false;
    }
    final offset = (firstChild?.parentData as RenderCanvasParentData).offset;
    final Matrix4 transform = Matrix4.identity()
      ..translate(offset.dx + ctx.offset.dx, offset.dy + ctx.offset.dy)
      ..scale(ctx.scale);

    bool anyHit = false;

    result.addWithPaintTransform(
      transform: transform,
      position: position,
      hitTest: (BoxHitTestResult transformedResult, Offset transformedPos) {
        // Walk children back-to-front
        RenderBox? child = lastChild;
        int idx = childCount - 1;
        while (child != null) {
          // final parentData = child.parentData as RenderCanvasParentData?;
          final stroke = ctx.getWidgetStrokeByIdx(idx);
          final childOrigin = stroke.boundingBox.topLeft;
          final localPos = transformedPos - childOrigin;

          // Check this child
          if (child.hitTest(transformedResult, position: localPos)) {
            anyHit = true;
            // note: DON'T return true here, so we keep checking other children
          }

          child = childBefore(child);
          idx--;
        }
        // Return false so addWithPaintTransform continues (though here there's only one call)
        return false;
      },
    );

    return anyHit;
  }


  void strokePaint(Canvas canvas, Size size, Offset offset) {
    canvas.save();
    canvas.translate(offset.dx + ctx.offset.dx, offset.dy + ctx.offset.dy);
    canvas.scale(ctx.scale);

    // print(
    //   "Drawing ${ctx.strokes.length} strokes at offset ${ctx.offset} with scale ${ctx.scale}",
    // );
    for (final stroke in ctx.strokes.where((s) => ctx.wantDrawStroke(s.sid))) {
      stroke.draw(canvas, size);
    }

    ctx.selectedTool.drawActive(canvas, size, ctx);

    canvas.restore();
  }
}
