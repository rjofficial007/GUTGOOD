/// App-wide appearance choice, intentionally independent of the device OS.
///
/// GutGood uses its iOS-inspired visual language on both Android and iOS;
/// platform APIs and navigation mechanics continue to use the real platform.
abstract final class AppVisualStyle {
  static bool get useCupertinoLook => true;
}
