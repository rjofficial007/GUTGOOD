part of 'scan_result_widgets.dart';

/// Scan footer presentation component.

class ScanFooterCard extends StatelessWidget {
  const ScanFooterCard({super.key});

  @override
  Widget build(BuildContext context) {
    final t = context.bentoTheme;
    final palette = t.bento(BentoTone.mint);

    return Container(
      constraints: BoxConstraints(minHeight: 80.w),
      decoration: BoxDecoration(gradient: palette.gradient, borderRadius: BorderRadius.circular(20.w)),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20.w),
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
                  child: Image.asset(AppAssets.patternFood, width: 68.w, fit: BoxFit.contain, alignment: Alignment.centerRight),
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
                    child: Icon(AppIcons.leaf, size: 22.w, color: palette.footForeground),
                  ),
                  Gap.w12,
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(right: 50.w),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            AppStrings.scanFooterTitle,
                            softWrap: true,
                            style: AppTextStyles.resolve(AppTextRole.bodySmall, weight: AppTextWeight.bold, height: 1.2).copyWith(color: t.textPrimary),
                          ),
                          Gap.h3,
                          Text(
                            AppStrings.scanFooterBody,
                            softWrap: true,
                            style: AppTextStyles.resolve(AppTextRole.caption, weight: AppTextWeight.medium, height: 1.35).copyWith(color: t.textSecondary),
                          ),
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

/// 🌟 Cycle Insight Section
