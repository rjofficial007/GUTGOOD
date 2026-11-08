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
      constraints: BoxConstraints(minHeight: 100.w),
      decoration: BoxDecoration(gradient: palette.gradient, borderRadius: BorderRadius.circular(22.w)),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22.w),
        child: Stack(
          alignment: Alignment.centerLeft,
          children: [
            Positioned(
              right: 4.w,
              top: 4.w,
              bottom: 4.w,
              child: ExcludeSemantics(
                child: Opacity(
                  opacity: 0.4,
                  child: Image.asset(AppAssets.cycleSync, width: 68.w, fit: BoxFit.contain, alignment: Alignment.centerRight),
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 12.w),
              child: Row(
                children: [
                  Container(
                    width: 42.w,
                    height: 42.w,
                    decoration: BoxDecoration(color: palette.tagBackground, shape: BoxShape.circle),
                    alignment: Alignment.center,
                    child: Icon(AppIcons.flower, size: 22.w, color: palette.footForeground),
                  ),
                  Gap.w12,
                  Expanded(
                    child: Padding(
                      // Reserve space for the decorative plant while allowing
                      // dynamic descriptions to wrap and grow the card.
                      padding: EdgeInsets.only(right: 42.w),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (hasKnownPhase) ...[
                            Gap.h2,
                            Text(
                              insight.phase.trim(),
                              softWrap: true,
                              style: AppTextStyles.resolve(AppTextRole.bodySmall, weight: AppTextWeight.bold, height: 1.2).copyWith(color: t.textPrimary),
                            ),
                          ],
                          if (hasDescription) ...[
                            if (hasKnownPhase) Gap.h3,
                            Text(
                              insight.description.trim(),
                              softWrap: true,
                              style: AppTextStyles.resolve(AppTextRole.caption, weight: AppTextWeight.medium, height: 1.35).copyWith(color: t.textSecondary),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
