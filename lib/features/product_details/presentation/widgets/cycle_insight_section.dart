part of 'scan_result_widgets.dart';

/// Cycle insight presentation component.

class CycleInsightSection extends StatelessWidget {
  const CycleInsightSection({super.key, required this.insight});
  final CycleInsight insight;

  @override
  Widget build(BuildContext context) {
    final t = context.bentoTheme;
    final palette = t.bento(BentoTone.pink);
    final hasKnownPhase = insight.phase.trim().isNotEmpty && insight.phase.trim().toLowerCase() != 'unknown';
    final hasDescription = insight.description.trim().isNotEmpty;

    return Container(
      padding: EdgeInsets.all(BentoMetrics.padding.w),
      decoration: BoxDecoration(gradient: palette.gradient, borderRadius: BorderRadius.circular(BentoMetrics.radius.w)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          BentoCardHeader(title: AppStrings.cycleInsightLabel, icon: AppIcons.sparkles, textColor: palette.tagForeground, iconColor: palette.tagForeground),
          Gap.h12,
          if (hasKnownPhase)
            Text(
              insight.phase,
              softWrap: true,
              style: AppTextStyles.resolve(
                    AppTextRole.callout,
                    display: false,
                    weight: AppTextWeight.semibold,
                    height: 1.3,
                  )
                  .copyWith(
                    color: t.textPrimary,
                  ),
            ),
          if (hasKnownPhase && hasDescription) Gap.h6,
          if (hasDescription)
            Text(
              insight.description,
              style: AppTextStyles.resolve(
                    AppTextRole.footnote,
                    display: false,
                    weight: AppTextWeight.medium,
                    height: 1.5,
                  )
                  .copyWith(
                    color: t.textSecondary,
                  ),
            ),
          if (insight.tags != null && insight.tags!.isNotEmpty) ...[
            Gap.h12,
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: insight.tags!
                  .map(
                    (tag) => Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(color: palette.tagBackground, borderRadius: BorderRadius.circular(100)),
                      child: Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 6.w,
                        children: [
                          Icon(_getIcon(tag.icon), size: 12.sp, color: palette.tagForeground),
                          Text(
                            tag.text,
                            softWrap: true,
                            style: AppTextStyles.resolve(
                                  AppTextRole.caption2,
                                  display: false,
                                  weight: AppTextWeight.semibold,
                                  height: 1.2,
                                )
                                .copyWith(
                                  color: palette.tagForeground,
                                ),
                          ),
                        ],
                      ),
                    ),
                  )
                  .toList(),
            ),
          ],
        ],
      ),
    );
  }

  IconData _getIcon(String icon) {
    switch (icon.toLowerCase()) {
      case 'zap':
        return AppIcons.zap;
      case 'leaf':
        return AppIcons.leaf;
      case 'sparkles':
      case 'sparkle':
        return AppIcons.sparkles;
      case 'activity':
        return AppIcons.activity;
      default:
        return AppIcons.sparkles;
    }
  }
}

