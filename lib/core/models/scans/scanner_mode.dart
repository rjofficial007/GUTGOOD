/// Defines the available scanning modes in the GutGood app.
enum ScannerMode { food, menu, label }

class ScannerModeOption {
  const ScannerModeOption({required this.mode, required this.label});
  final ScannerMode mode;
  final String label;
}
