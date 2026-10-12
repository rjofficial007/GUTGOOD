part of 'scan_detail_sections.dart';

/// Scan serving toggle component.

class _ServingToggle extends StatelessWidget {
  const _ServingToggle({required this.per100g, required this.perServing, required this.perServingActive, required this.onChanged});

  final String per100g;
  final String perServing;
  final bool perServingActive;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = context.appColorScheme;
    final isCupertino = AppVisualStyle.useCupertinoLook;
    return Container(
      width: double.infinity,
      padding: isCupertino ? EdgeInsets.zero : EdgeInsets.all(4.0.w),
      decoration: BoxDecoration(color: scheme.surfaceSubtle, borderRadius: BorderRadius.circular(AppSizes.r100)),
      child: Row(
        children: [
          _option(context, label: per100g, active: !perServingActive, isCupertino: isCupertino, onTap: () => onChanged(false)),
          _option(context, label: perServing, active: perServingActive, isCupertino: isCupertino, onTap: () => onChanged(true)),
        ],
      ),
    );
  }

  Widget _option(BuildContext context, {required String label, required bool active, required bool isCupertino, required VoidCallback onTap}) {
    final scheme = context.appColorScheme;
    final visual = AnimatedContainer(
      duration: AccessibilityMotion.duration(context, const Duration(milliseconds: 180)),
      padding: EdgeInsets.symmetric(vertical: AppSizes.p8),
      decoration: BoxDecoration(color: active ? scheme.elevatedSurface : Colors.transparent, borderRadius: BorderRadius.circular(AppSizes.r100)),
      alignment: Alignment.center,
      child: Text(
        label,
        textAlign: TextAlign.center,
        softWrap: true,
        style: context.captionBold.copyWith(color: active ? scheme.textPrimary : scheme.textMuted, fontSize: AppTextRole.caption.fontSize),
      ),
    );
    return Expanded(
      child: Semantics(
        label: label,
        button: true,
        selected: active,
        onTap: onTap,
        excludeSemantics: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: isCupertino
              ? ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 44),
                  child: Center(child: SizedBox(width: double.infinity, child: visual)),
                )
              : visual,
        ),
      ),
    );
  }
}
