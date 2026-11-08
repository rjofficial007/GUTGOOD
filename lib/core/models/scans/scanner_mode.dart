/// Defines the available scanning modes in the GutGood app.
enum ScannerMode { barcode, food, menu, label }

class ScannerFeatureFlags {
  const ScannerFeatureFlags._();

  /// Re-enable when barcode scanning is ready to return to the app UI.
  static const bool barcodeScanningEnabled = false;
}

class ScannerModeOption {
  const ScannerModeOption({required this.mode, required this.label});
  final ScannerMode mode;
  final String label;
}
