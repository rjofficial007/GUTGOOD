import 'package:flutter/widgets.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:gutgood/core/utils/accessibility_motion.dart';

extension AccessibilityMotionAnimate on Widget {
  Animate animateRespectingAccessibility(BuildContext context) => animate(
    value: AccessibilityMotion.shouldReduceMotion(context) ? 1.0 : null,
  );
}
