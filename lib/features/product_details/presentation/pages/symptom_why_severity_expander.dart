part of 'symptom_detail_screen.dart';

/// Symptom severity explanation component.

class _WhySeverityExpander extends StatefulWidget {
  const _WhySeverityExpander({required this.factors, required this.bandColor});
  final List<_SymptomFactor> factors;
  final Color bandColor;

  @override
  State<_WhySeverityExpander> createState() => _WhySeverityExpanderState();
}

class _WhySeverityExpanderState extends State<_WhySeverityExpander> {
  var _open = false;

  @override
  Widget build(BuildContext context) {
    final t = context.bentoTheme;
    final isCupertino = AppVisualStyle.useCupertinoLook;
    final visual = Container(
      padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
      decoration: BoxDecoration(color: widget.bandColor.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(10.r)),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(AppIcons.chartPie, size: 14.sp, color: widget.bandColor),
          Gap.w6,
          Text(
            'Why this severity',
            style: AppTextStyles.resolve(
                  AppTextRole.subheadline,
                  display: false,
                  weight: AppTextWeight.semibold,
                  height: 1.2,
                )
                .copyWith(
                  color: t.textPrimary,
                ),
          ),
          Gap.w4,
          AnimatedRotation(
            turns: _open ? 0.5 : 0.0,
            duration: AccessibilityMotion.duration(context, const Duration(milliseconds: 200)),
            child: Icon(Icons.keyboard_arrow_down_rounded, size: 20.sp, color: t.textSecondary),
          ),
        ],
      ),
    );
    return Column(
      children: [
        Semantics(
          button: true,
          label: 'Why this severity',
          expanded: _open,
          onTap: () => setState(() => _open = !_open),
          excludeSemantics: true,
          child: InkWell(
            onTap: () => setState(() => _open = !_open),
            borderRadius: BorderRadius.circular(10.r),
            child: isCupertino ? SizedBox(height: 44, child: Center(child: visual)) : visual,
          ),
        ),
        if (_open) ...[
          Gap.h10,
          Container(
            padding: EdgeInsets.all(12.w),
            decoration: BoxDecoration(color: t.cardBackground, borderRadius: BorderRadius.circular(12.r)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ...widget.factors.map((f) => _SymptomFactorRow(factor: f)),
                Gap.h8,
                Divider(color: t.border.withValues(alpha: 0.4), height: 1),
                Gap.h8,
                Text(
                  'Severity is logged on a 1-10 scale based on physical discomfort and associated body signals.',
                  style: AppTextStyles.resolve(
                        AppTextRole.footnote,
                        display: false,
                        weight: AppTextWeight.regular,
                        height: 1.3,
                      )
                      .copyWith(
                        color: t.textQuaternary,
                      ),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

