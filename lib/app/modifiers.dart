import 'package:flutter/material.dart';

class Modifiers {
  double strokeWidth = 1.0;
  Color strokeColor = Colors.black;

  Modifiers();

  // ------------- DROPDOWN WIDGETS -------------

  /// Dropdown for picking a stroke width
  Widget strokeWidthDropdown({ ValueChanged<double>? onChanged }) =>
      DropdownButton<double>(
        value: strokeWidth,
        items: [1.0, 2.0, 3.0, 4.0, 5.0]
            .map((w) => DropdownMenuItem(value: w, child: Text('$w')))
            .toList(),
        onChanged: (val) {
          strokeWidth = val!;
          if (onChanged != null) onChanged(val);
        },
      );

  /// Dropdown for picking a stroke color
  Widget colorDropdown({ ValueChanged<Color>? onChanged }) =>
      DropdownButton<Color>(
        value: strokeColor,
        items: const [
          DropdownMenuItem(value: Colors.black, child: Text('Black')),
          DropdownMenuItem(value: Colors.red, child: Text('Red')),
          DropdownMenuItem(value: Colors.blue, child: Text('Blue')),
          DropdownMenuItem(value: Colors.green, child: Text('Green')),
        ],
        onChanged: (val) {
          strokeColor = val!;
          if (onChanged != null) onChanged(val);
        },
      );
}