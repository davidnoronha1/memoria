import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:memoria/ctx.dart';
import 'package:memoria/strokes/stroke.dart';
import 'package:memoria/strokes/widget_stroke.dart';
import 'package:memoria/tools/transform.dart';

class RenderCanvas extends MultiChildRenderObjectWidget {
  final Context ctx;
  RenderCanvas({super.key, required this.ctx, required super.children}) {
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
    with
        ContainerRenderObjectMixin<RenderBox, RenderCanvasParentData>,
        WidgetsBindingObserver {
  final Context ctx;

  RenderRenderCanvas(this.ctx) {
    WidgetsBinding.instance.addObserver(this);
    ctx.renderRenderCanvas = this;
  }

  @override
  bool get isRepaintBoundary => true;

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! RenderCanvasParentData) {
      child.parentData = RenderCanvasParentData();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    print("AppLifecycleState changed to $state");
    switch (state) {
      case AppLifecycleState.resumed:
        ctx.windowVisible = true;
        break;
      case AppLifecycleState.inactive:
      case AppLifecycleState.paused:
      case AppLifecycleState.detached:
      case AppLifecycleState.hidden:
        ctx.windowVisible = false;
        break;
    }
  }

  @override
  void performLayout() {
    size = constraints.biggest;
    int idx = 0;
    for (var child = firstChild; child != null; child = childAfter(child)) {
      final widget = ctx.strokes.getWidgetStrokeByIdx(idx);
      if (widget == null) {
        idx++;
        continue;
      }
      final bb = widget.boundingBox;
      final box = bb.width > 0 && bb.height > 0
          ? BoxConstraints.tight(bb.size)
          : BoxConstraints.tight(Rect.fromLTWH(0, 0, 50, 50).size);

      child.layout(
        // limit children to a max height of 50
        box,
      );
      idx++;
    }
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    // if (!ctx.windowVisible) return;
    // final canvas = context.canvas;
    // strokePaint(canvas, size, offset);

    Matrix4 tmat = Matrix4.identity()
      ..translate(offset.dx + ctx.offset.dx, offset.dy + ctx.offset.dy)
      ..scale(ctx.scale);

    final toPaint = ctx.strokes.strokesInDrawOrder();
    for (final stroke in toPaint) {
      if (stroke is WidgetStroke) {
        context.pushTransform(true, Offset.zero, tmat, (tdraw, toffset) {
          _drawChild(tdraw, toffset, stroke);
        });
      } else {
        _drawStroke(context.canvas, offset, stroke);
      }
    }

    _drawToolbeltActive(context.canvas, offset);
  }

  @override
  bool hitTestSelf(Offset position) => true;

  @override
  void handleEvent(PointerEvent event, HitTestEntry entry) {
    if (!ctx.windowVisible) return;
    markNeedsPaint();
  }

  // void _childrenPaint(PaintingContext draw, Offset offset) {
  //   int idx = 0;
  //   for (var child = firstChild; child != null; child = childAfter(child)) {
  //     final stroke = ctx.strokes.getWidgetStrokeByIdx(idx);
  //     if (ctx.wantDrawStroke(stroke.sid)) {
  //       draw.paintChild(child, offset + stroke.boundingBox.topLeft);
  //     }
  //     idx++;
  //   }
  // }

  void _drawChild(PaintingContext draw, Offset offset, WidgetStroke stroke) {
    var ch = firstChild;
    int idx = ctx.strokes.widgetStrokes.toList().indexOf(stroke);
    for (int i = 0; i < idx; i++) {
      if (ch == null) return;
      ch = childAfter(ch);
    }
    if (ch != null) {
      draw.paintChild(ch, offset + stroke.boundingBox.topLeft);
    }
  }

  void _drawToolbeltActive(Canvas canvas, Offset offset) {
    canvas.save();
    canvas.translate(offset.dx + ctx.offset.dx, offset.dy + ctx.offset.dy);
    canvas.scale(ctx.scale);
    ctx.toolbelt.selectedTool.drawActive(canvas, size, ctx);
    canvas.restore();
  }

  void _drawStroke(Canvas canvas, Offset offset, BaseStroke stroke) {
    canvas.save();
    canvas.translate(offset.dx + ctx.offset.dx, offset.dy + ctx.offset.dy);
    canvas.scale(ctx.scale);
    stroke.draw(canvas, size);
    canvas.restore();
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    if (!ctx.windowVisible) return false;
    if (ctx.toolbelt.selectedTool is TransformTool || firstChild == null) {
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
          final stroke = ctx.strokes.getWidgetStrokeByIdx(idx);
          if (stroke == null) {
            child = childBefore(child);
            idx--;
            continue;
          }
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

  // void strokePaint(Canvas canvas, Size size, Offset offset) {
  //   canvas.save();
  //   canvas.translate(offset.dx + ctx.offset.dx, offset.dy + ctx.offset.dy);
  //   canvas.scale(ctx.scale);

  //   // print(
  //   //   "Drawing ${ctx.strokes.length} strokes at offset ${ctx.offset} with scale ${ctx.scale}",
  //   // );
  //   for (final stroke in ctx.strokes.allStrokes.where((s) => ctx.wantDrawStroke(s.sid))) {
  //     stroke.draw(canvas, size);
  //   }

  //   ctx.toolbelt.selectedTool.drawActive(canvas, size, ctx);

  //   canvas.restore();
  // }
}
