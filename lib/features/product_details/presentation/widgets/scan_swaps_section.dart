part of 'scan_result_widgets.dart';

/// Better-swap presentation components for scan results.
class ScanSwapsSection extends StatelessWidget {
  const ScanSwapsSection({super.key, required this.foodSwap});
  final FoodSwap foodSwap;

  @override
  Widget build(BuildContext context) {
    final t = context.bentoTheme;
    final alternatives = foodSwap.alternatives;
    if (alternatives.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: t.orange.withAlpha(26), shape: BoxShape.circle),
              child: Icon(AppIcons.lightbulb, size: 22.sp, color: t.orange),
            ),
            Gap.w12,
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    AppStrings.betterSwapsLabel,
                    style: AppTextStyles.resolve(AppTextRole.bodySmall, weight: AppTextWeight.semibold).copyWith(color: t.textPrimary),
                  ),
                  Text(
                    'Options based on the available food data.',
                    style: AppTextStyles.resolve(AppTextRole.caption, weight: AppTextWeight.regular).copyWith(color: t.textSecondary),
                  ),
                ],
              ),
            ),
          ],
        ),
        Gap.h12,
        ...alternatives.map((alternative) {
          final swap = ProductSwap.fromMap(alternative.toMap());
          final tag = alternative.tag?.trim().isNotEmpty == true
              ? alternative.tag!.trim()
              : 'TRY THIS';
          return Padding(
            padding: EdgeInsets.only(bottom: 8.h),
            child: _ScanSwapRecommendationCard(
              title: alternative.name,
              subtitle: alternative.reason ?? alternative.whyBetterOption ?? '',
              imageKeyword: alternative.imageKeyword?.trim().isNotEmpty == true ? alternative.imageKeyword!.trim() : alternative.name,
              imageUrl: swap.imageUrl,
              tag: tag,
              onTap: () => context.push(AppRoutes.swapDetail, extra: swap),
            ),
          );
        }),
      ],
    );
  }
}

/// Full-width scan-result swap card, styled like the scan's other factor rows.
class _ScanSwapRecommendationCard extends StatelessWidget {
  const _ScanSwapRecommendationCard({
    required this.title,
    required this.subtitle,
    required this.imageKeyword,
    required this.imageUrl,
    required this.tag,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final String imageKeyword;
  final String? imageUrl;
  final String tag;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.bentoTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final tagColor = t.positive;
    final cleanSubtitle = subtitle.trim();
    final cleanTag = tag.trim();
    final showTag = cleanTag.isNotEmpty && cleanTag.toLowerCase() != 'unknown' && cleanTag.toLowerCase() != 'string';
    final radius = BorderRadius.circular(16.r);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        child: Ink(
          decoration: BoxDecoration(
            color: t.cardBackground,
            borderRadius: radius,
            border: Border.all(color: t.border.withValues(alpha: isDark ? 0.9 : 0.75)),
          ),
          child: Padding(
            padding: EdgeInsets.all(10.w),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12.r),
                  child: SizedBox(
                    width: 88.w,
                    height: 88.w,
                    child: DynamicFoodImage(
                      keyword: imageKeyword,
                      imageUrl: imageUrl,
                      width: 88.w,
                      height: 88.w,
                      fit: BoxFit.cover,
                      fallbackWidth: 400,
                      fallbackHeight: 400,
                      placeholder: ColoredBox(
                        color: t.tileBackground,
                        child: Icon(AppIcons.image, size: 22.sp, color: t.textQuaternary),
                      ),
                      errorWidget: ColoredBox(
                        color: t.tileBackground,
                        child: Icon(AppIcons.image, size: 22.sp, color: t.textQuaternary),
                      ),
                    ),
                  ),
                ),
                Gap.w12,
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title.capitalizeFirst(),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.resolve(AppTextRole.bodySmall, weight: AppTextWeight.semibold, height: 1.2).copyWith(color: t.textPrimary),
                      ),
                      if (cleanSubtitle.isNotEmpty) ...[
                        Gap.h2,
                        Text(
                          cleanSubtitle.capitalizeFirst(),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.resolve(AppTextRole.caption, height: 1.3).copyWith(color: t.textSecondary),
                        ),
                      ],
                      if (showTag) ...[
                        Gap.h6,
                        Container(
                          padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
                          decoration: BoxDecoration(
                            color: tagColor.withValues(alpha: isDark ? 0.24 : 0.11),
                            borderRadius: BorderRadius.circular(100.r),
                          ),
                          child: Text(
                            cleanTag.capitalizeFirst(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.resolve(AppTextRole.caption, weight: AppTextWeight.semibold).copyWith(color: tagColor),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                Gap.w8,
                Container(
                  padding: EdgeInsets.all(5.w),
                  decoration: BoxDecoration(color: t.tileBackground, shape: BoxShape.circle),
                  child: Icon(AppIcons.chevronRight, size: 14.sp, color: t.textTertiary),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 🌟 Section 8: Additives (modern cards → additive detail; clean state when none).
