import 'package:memoria/tools/add_object.dart';
import 'package:memoria/tools/clear_canvas.dart';
import 'package:memoria/tools/eraser.dart';
import 'package:memoria/tools/lasso_tool.dart';
import 'package:memoria/tools/pencil.dart';
import 'package:memoria/tools/tool.dart';
import 'package:memoria/tools/transform.dart';
import 'package:memoria/ui/modifiers.dart';

class Toolbelt {
  Tool selectedTool = Pencil(); // Default tool is Pencil
  Set<Tool> tools = {};
  Modifiers modifiers = Modifiers();

  Toolbelt() {
    tools.addAll([
      selectedTool,
      ClearTool(),
      Eraser(),
      TransformTool(),
      AddObjectTool(),
      LassoTool(),
    ]);
  }
}
