import 'dart:ui';

extension RectUtils on Rect {
  Rect expandOutward(double amount) {
    return Rect.fromCenter(center: center, width: width * amount, height: height * amount);
  }
}