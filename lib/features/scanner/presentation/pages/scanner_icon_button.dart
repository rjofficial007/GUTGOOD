part of 'super_scanner_screen.dart';

/// Scanner icon-button component.

class _SimpleIconButton extends StatelessWidget {
  const _SimpleIconButton({required this.icon, required this.label, this.iconColor = AppPalette.white, required this.onTap});
  final IconData icon;
  final String label;
  final Color iconColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    void activate() {
      unawaited(HapticFeedback.lightImpact());
      onTap();
    }

    return Semantics(
      label: label,
      button: true,
      onTap: activate,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: activate,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Icon(icon, color: iconColor, size: 24),
        ),
      ),
    );
  }
}
