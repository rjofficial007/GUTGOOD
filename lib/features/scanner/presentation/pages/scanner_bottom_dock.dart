part of 'super_scanner_screen.dart';

/// Scanner bottom-dock component.

class _ScannerBottomDock extends StatelessWidget {
  const _ScannerBottomDock({
    required this.modePageController,
    required this.currentMode,
    required this.isProcessing,
    required this.modes,
    required this.onGalleryTap,
    required this.onShutterTap,
    required this.onModeChanged,
  });

  final PageController modePageController;
  final ScannerMode currentMode;
  final bool isProcessing;
  final List<ScannerModeOption> modes;
  final VoidCallback onGalleryTap;
  final VoidCallback onShutterTap;
  final Function(int) onModeChanged;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      SizedBox(
        height: math
            .max(
              44.0,
              MediaQuery.textScalerOf(context).scale(AppTextRole.body.fontSize) *
                      AppTextRole.body.lineHeight *
                      2 +
                  8,
            )
            .toDouble(),
        child: PageView.builder(
          controller: modePageController,
          itemCount: modes.length,
          onPageChanged: onModeChanged,
          padEnds: true,
          physics: const BouncingScrollPhysics(),
          itemBuilder: (context, index) {
            final modeItem = modes[index];
            final isActive = currentMode == modeItem.mode;
            return Center(
              child: Opacity(
                opacity: isActive ? 1.0 : 0.4,
                child: Text(
                  modeItem.label,
                  textAlign: TextAlign.center,
                  softWrap: true,
                  style: AppTextStyles.resolve(
                    AppTextRole.body,
                    display: false,
                    weight: AppTextWeight.semibold,
                  ).copyWith(color: AppPalette.white),
                ),
              ),
            );
          },
        ),
      ),
      const SizedBox(height: 16),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _SimpleIconButton(icon: AppIcons.image, label: AppStrings.pickFromGallery, onTap: onGalleryTap),
            _ShutterButton(onTap: isProcessing ? null : onShutterTap, isActive: true, isProcessing: isProcessing),
            _SimpleIconButton(
              icon: AppIcons.refreshCw,
              label: AppStrings.switchCamera,
              onTap: () {
                final state = context.findAncestorStateOfType<_SuperScannerScreenState>();
                state?._scannerController.switchCamera();
              },
            ),
          ],
        ),
      ),
    ],
  );
}
