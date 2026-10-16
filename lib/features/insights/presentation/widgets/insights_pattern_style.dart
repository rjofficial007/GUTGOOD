import 'package:flutter/material.dart';
import 'package:gutgood/core/utils/responsive.dart';

/// Shared color and surface tokens used by the active score and observation cards.
abstract final class PatternSurface {
  static bool isDark(BuildContext context) => Theme.of(context).brightness == Brightness.dark;

  static Color ink(BuildContext context) => isDark(context) ? const Color(0xFFF5F7FA) : const Color(0xFF181A2C);

  static Color faint(BuildContext context) => isDark(context) ? const Color(0xFF8D96A5) : const Color(0xFF8A8E9E);

  static Color card(BuildContext context) => isDark(context) ? const Color(0xFF121316) : Colors.white;

  static List<BoxShadow> softShadow(BuildContext context) => isDark(context)
      ? const []
      : [BoxShadow(color: const Color(0xFF141828).withValues(alpha: 0.07), blurRadius: 26.w, offset: Offset(0, 10.w))];

}
