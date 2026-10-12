import 'package:flutter/widgets.dart';

/// Combines Flutter's remove-animations hint with the platform Reduce Motion flag.
class AccessibilityMotion {
  const AccessibilityMotion._();

  static bool shouldReduceMotion(BuildContext context) {
    final disableAnimations = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    final reduceMotion =
        WidgetsBinding.instance.platformDispatcher.accessibilityFeatures.reduceMotion;
    return disableAnimations || reduceMotion;
  }

  static Duration duration(BuildContext context, Duration normalDuration) =>
      shouldReduceMotion(context) ? Duration.zero : normalDuration;
}
