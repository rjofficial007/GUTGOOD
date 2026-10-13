part of 'highlight_detail_screen.dart';

/// Highlight trigger-stat presentation component.

class _TriggerStatCol extends StatelessWidget {
  const _TriggerStatCol({required this.icon, required this.iconBg, required this.iconColor, required this.label, required this.value, required this.subtext});

  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String label;
  final String value;
  final String subtext;

  @override
  Widget build(BuildContext context) {
    final theme = context.insightTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: EdgeInsets.all(10.w),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF2B191B) : const Color(0xFFFFF1EF),
        borderRadius: BorderRadius.circular(14.w),
        border: Border.all(color: isDark ? const Color(0xFFEF4444).withValues(alpha: 0.18) : const Color(0xFFFECACA)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 28.w,
            height: 28.w,
            decoration: BoxDecoration(color: iconBg, shape: BoxShape.circle),
            alignment: Alignment.center,
            child: Icon(icon, size: 14.w, color: iconColor),
          ),
          Gap.w8,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, softWrap: true, style: AppTextStyles.resolve(
                      AppTextRole.caption2,
                      display: false,
                      weight: AppTextWeight.semibold,
                      height: 1.2,
                    )
                    .copyWith(
                      color: theme.textTertiary,
                    )),
                Gap.h4,
                Text(value, softWrap: true, style: AppTextStyles.resolve(
                      AppTextRole.caption,
                      display: false,
                      weight: AppTextWeight.semibold,
                      height: 1.3,
                    )
                    .copyWith(
                      color: theme.textPrimary,
                    )),
                Gap.h2,
                Text(subtext, softWrap: true, style: AppTextStyles.resolve(
                      AppTextRole.caption2,
                      display: false,
                      height: 1.3,
                    )
                    .copyWith(
                      color: theme.textSecondary,
                    )),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

