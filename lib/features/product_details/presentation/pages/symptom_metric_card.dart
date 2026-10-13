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
    final valueRole = isNumber ? AppTextRole.subheadline : AppTextRole.caption;

    final bgStart = color.withValues(alpha: isDark ? 0.22 : 0.12);
    final bgEnd = color.withValues(alpha: isDark ? 0.12 : 0.04);

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [bgStart, bgEnd]),
        borderRadius: BorderRadius.circular(14.r),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: isDark ? 0.12 : 0.06),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      padding: EdgeInsets.symmetric(vertical: 10.h, horizontal: 4.w),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: color.withValues(alpha: isDark ? 0.28 : 0.18),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 20.sp, color: color),
          ),
          Gap.h8,
          Center(
            child: Text(
              value,
              style: AppTextStyles.resolve(
                    valueRole,
                    display: false,
                    weight: AppTextWeight.semibold,
                    height: 1.25,
                  )
                  .copyWith(
                    color: color,
                  ),
              textAlign: TextAlign.center,
              softWrap: true,
            ),
          ),
          Gap.h2,
          Text(
            label,
            style: AppTextStyles.resolve(
                  AppTextRole.caption2,
                  display: false,
                  weight: AppTextWeight.semibold,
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
