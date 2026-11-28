import 'package:gutgood/core/constants/app_assets.dart';
import 'package:gutgood/core/constants/app_sizes.dart';
import 'package:gutgood/core/models/scans/scan_result_details.dart';
import 'package:gutgood/core/theme/app_text_styles.dart';
import 'package:gutgood/core/theme/insight_bento_theme.dart';
import 'package:gutgood/core/utils/responsive.dart';
import 'package:material_ui/material_ui.dart';

/// Professional Bento-styled card for Cycle Sync insights inside Chat.
class CycleSyncChatCard extends StatelessWidget {
  const CycleSyncChatCard({super.key, required this.insight, this.onTap});

  final CycleInsight insight;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.bentoTheme;
    final palette = t.bento(BentoTone.pink);
    final phase = insight.phase.trim();
    final title = phase.isNotEmpty && phase.toLowerCase() != 'unknown' ? phase : 'Cycle insight';
    final description = insight.description.trim();
    final statusBadge = insight.statusBadge?.trim();
    final headline = insight.headline?.trim();
    final pairings = insight.pairings ?? const [];
    final tags = insight.tags ?? const <CycleTag>[];

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Stack(
          children: [
            // Subtle background illustration
            Positioned(
              right: -6.w,
              top: -6.w,
              child: ExcludeSemantics(
                child: Opacity(
                  opacity: 0.18,
                  child: Image.asset(AppAssets.cycleSync, width: 80.w, fit: BoxFit.contain),
                ),
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ── Header Row: Icon Avatar + Category & Phase Title ──
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Container(
                      width: 54.w,
                      height: 54.w,
                      decoration: BoxDecoration(color: palette.tagBackground, shape: BoxShape.rectangle, borderRadius: const BorderRadius.all(Radius.circular(12))),
                      alignment: Alignment.center,
                      child: Image.asset(AppAssets.cycleSyncWoman, width: 40.w, height: 40.w, fit: BoxFit.contain),
                    ),
                    Gap.w12,
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'CYCLE SYNC',
                            style: AppTextStyles.resolve(AppTextRole.caption, weight: AppTextWeight.bold, height: 1.1).copyWith(color: palette.footForeground, fontSize: 11.5.sp, letterSpacing: 1.0),
                          ),
                          Gap.h2,
                          Text(
                            title,
                            style: AppTextStyles.resolve(AppTextRole.bodySmall, weight: AppTextWeight.bold, height: 1.25).copyWith(color: t.textPrimary, fontSize: 17.5.sp),
                          ),
                          // ── Status Badge Chip ──
                          if (statusBadge != null && statusBadge.isNotEmpty) ...[
                            Gap.h3,
                            Text(
                              statusBadge,
                              style: AppTextStyles.resolve(AppTextRole.caption, weight: AppTextWeight.semibold, height: 1.2).copyWith(color: palette.footForeground, fontSize: 13.5.sp),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),

                // ── Headline ──
                if (headline != null && headline.isNotEmpty) ...[
                  Gap.h12,
                  Text(
                    headline,
                    softWrap: true,
                    style: AppTextStyles.resolve(AppTextRole.bodySmall, weight: AppTextWeight.bold, height: 1.35).copyWith(color: t.textPrimary, fontSize: 16.5.sp),
                  ),
                ],

                // ── Description ──
                if (description.isNotEmpty) ...[
                  Gap.h8,
                  Text(
                    description,
                    softWrap: true,
                    style: AppTextStyles.resolve(AppTextRole.caption, weight: AppTextWeight.medium, height: 1.45).copyWith(color: t.textSecondary, fontSize: 15.5.sp),
                  ),
                ],

                // ── Pairings Section ──
                if (pairings.isNotEmpty) ...[
                  Gap.h12,
                  Text(
                    'Try pairing with:',
                    style: AppTextStyles.resolve(AppTextRole.caption, weight: AppTextWeight.bold, height: 1.2).copyWith(color: t.textPrimary, fontSize: 14.5.sp),
                  ),
                  Gap.h6,
                  for (final p in pairings)
                    Padding(
                      padding: EdgeInsets.only(bottom: 4.w),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 5.w,
                            height: 5.w,
                            margin: EdgeInsets.only(top: 7.w, right: 8.w),
                            decoration: BoxDecoration(color: palette.footForeground, shape: BoxShape.circle),
                          ),
                          Expanded(
                            child: Text.rich(
                              TextSpan(
                                style: AppTextStyles.resolve(AppTextRole.caption, weight: AppTextWeight.medium, height: 1.45).copyWith(color: t.textSecondary, fontSize: 14.5.sp),
                                children: [
                                  TextSpan(
                                    text: p.food.trim(),
                                    style: AppTextStyles.resolve(AppTextRole.caption, weight: AppTextWeight.bold, height: 1.45).copyWith(color: t.textSecondary, fontSize: 14.5.sp),
                                  ),
                                  if (p.nutrient.trim().isNotEmpty) TextSpan(text: ' — ${p.nutrient.trim()}'),
                                  if (p.reason.trim().isNotEmpty) TextSpan(text: '. ${p.reason.trim()}'),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],

                // ── Legacy Tag Chips ──
                if (tags.isNotEmpty) ...[
                  Gap.h10,
                  Wrap(
                    spacing: AppSizes.p6,
                    runSpacing: AppSizes.p6,
                    children: [
                      for (final tag in tags)
                        Container(
                          padding: EdgeInsets.symmetric(horizontal: AppSizes.p10, vertical: AppSizes.p6),
                          decoration: BoxDecoration(color: palette.tagBackground, borderRadius: BorderRadius.circular(AppSizes.r100)),
                          child: Text(
                            tag.text,
                            style: AppTextStyles.resolve(AppTextRole.caption, weight: AppTextWeight.semibold).copyWith(color: palette.footForeground, fontSize: 13.sp),
                          ),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}
