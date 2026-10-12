import 'dart:math' as math;

import 'package:flutter/material.dart';

class Responsive {
  static late MediaQueryData _mediaQueryData;
  static late double screenWidth;
  static late double screenHeight;

  // Base design dimensions (iPhone 14/15/16 - 393x852)
  static const double _baseWidth = 393.0;
  static const double _baseHeight = 852.0;

  static void init(BuildContext context) {
    _mediaQueryData = MediaQuery.of(context);
    screenWidth = _mediaQueryData.size.width;
    screenHeight = _mediaQueryData.size.height;
  }

  static double get scaleWidth => screenWidth / _baseWidth;
  static double get scaleHeight => screenHeight / _baseHeight;

  // Keep text proportional to the smaller viewport dimension.
  static double get scaleText => math.min(scaleWidth, scaleHeight);

  // Legacy viewport-scaled size; retain for non-text geometry and decorative
  // text art kept at a tile-relative size. Readable text should use readableSp.
  static double sp(double size) => size * scaleText;

  /// Readable text stays in logical points across iPhone sizes. Flutter's
  /// ambient TextScaler applies Dynamic Type after this floor; viewport width
  /// must not shrink a text style before the user's accessibility setting.
  static double readableSp(double size) => ensureReadableFontSize(size);

  /// Keeps ad-hoc compact metadata at 12pt minimum without capping Dynamic Type.
  /// Native semantic caption2 styles may still use Apple's 11pt role.
  static double ensureReadableFontSize(double size) => size < 12 ? 12 : size;

  // Relative width
  static double w(double width) => width * scaleWidth;

  // Relative height
  static double h(double height) => height * scaleHeight;

  // Radius (typically follows width scaling or min of both)
  static double r(double radius) => radius * scaleText;
}

extension ResponsiveExtension on num {
  double get w => Responsive.w(toDouble());
  double get h => Responsive.h(toDouble());
  static double _sp(num val) => Responsive.sp(val.toDouble());
  double get sp => _sp(this);
  double get readableSp => Responsive.readableSp(toDouble());
  double get r => Responsive.r(toDouble());
}
