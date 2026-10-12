part of 'bento_widgets.dart';

class BentoCta extends StatelessWidget {
  const BentoCta({super.key, required this.label, this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.bentoTheme;
    final isCupertino = AppVisualStyle.useCupertinoLook;
    final scaledHeight = BentoMetrics.ctaHeight.w;
    final targetHeight = isCupertino && scaledHeight < 44 ? 44.0 : scaledHeight;
    return Semantics(
      button: onTap != null,
      label: label,
      enabled: onTap != null,
      onTap: onTap,
      excludeSemantics: true,
      child: SizedBox(
        width: double.infinity,
        height: targetHeight,
        child: Material(
          color: t.ctaBackground,
          borderRadius: BorderRadius.circular(BentoMetrics.ctaRadius.w),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(BentoMetrics.ctaRadius.w),
            child: Center(
              child: Text(
                label,
                style: AppTextStyles.resolve(
                      AppTextRole.footnoteComfortable,
                      display: false,
                      weight: AppTextWeight.semibold,
                      letterSpacing: 0,
                    ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
