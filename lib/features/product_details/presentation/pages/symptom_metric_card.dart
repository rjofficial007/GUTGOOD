part of 'symptom_detail_screen.dart';

/// Symptom metric card component.

class _MetricCard extends StatelessWidget {
  const _MetricCard({required this.icon, required this.color, required this.value, required this.label});

  final IconData icon;
  final Color color;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final t = context.bentoTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isNumber = RegExp(r'^\d+').hasMatch(value);
    final valueRole = isNumber ? AppTextRole.bodySmall : AppTextRole.caption;

    return Container(
      decoration: BoxDecoration(
        color: t.cardBackground,
        borderRadius: BorderRadius.circular(18.r),
        border: Border.all(color: t.border.withValues(alpha: isDark ? 0.9 : 0.65)),
      ),
      padding: EdgeInsets.symmetric(vertical: 12.h, horizontal: 6.w),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 36.w,
            height: 36.w,
            decoration: BoxDecoration(
              color: isDark
                  ? Color.alphaBlend(color.withValues(alpha: 0.22), t.cardBackground)
                  : color.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Icon(icon, size: 18.sp, color: color),
          ),
          Gap.h8,
          Center(
            child: Text(
              value,
              style: AppTextStyles.resolve(
                    valueRole,
                    weight: AppTextWeight.bold,
                    height: 1.25,
                  )
                  .copyWith(
                    color: t.textPrimary,
                  ),
              textAlign: TextAlign.center,
              softWrap: true,
            ),
          ),
          Gap.h2,
          Text(
            label,
            style: AppTextStyles.resolve(
                  AppTextRole.caption,
                  weight: AppTextWeight.medium,
                  height: 1.25,
                )
                .copyWith(
                  color: t.textSecondary,
                ),
            textAlign: TextAlign.center,
            softWrap: true,
          ),
        ],
      ),
    );
  }
}

/// 🌟 Section 4: Potential Triggers & Expert Analysis (matching ScanWatchSection).
