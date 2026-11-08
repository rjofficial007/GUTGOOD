import 'package:flutter/material.dart';
import 'package:gutgood/core/constants/app_assets.dart';
import 'package:gutgood/core/constants/app_sizes.dart';
import 'package:gutgood/core/models/scans/scan_result_details.dart';
import 'package:gutgood/core/theme/app_color_scheme.dart';
import 'package:gutgood/core/theme/app_text_styles.dart';
import 'package:gutgood/core/utils/responsive.dart';

/// Displays the cycle insight returned with an assistant scan response.
class CycleSyncChatCard extends StatelessWidget {
  const CycleSyncChatCard({super.key, required this.insight, required this.onTap});

  final CycleInsight insight;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final phase = insight.phase.trim();
    final title = phase.isNotEmpty && phase.toLowerCase() != 'unknown' ? phase : 'Cycle insight';
    final description = insight.description.trim();
    final tags = insight.tags ?? const <CycleTag>[];
    final radius = BorderRadius.circular(AppSizes.r18);

    return Semantics(
      button: true,
      label: 'Cycle Sync, $title. $description',
      onTap: onTap,
      child: Material(
        color: Colors.transparent,
        borderRadius: radius,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox.square(
                dimension: 48,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(AppSizes.r14),
                  child: ColoredBox(
                    color: isDark ? const Color(0xFF47253A) : const Color(0xFFFFEFF4),
                    child: Image.asset(AppAssets.cycleSyncWoman, fit: BoxFit.contain),
                  ),
                ),
              ),
              Gap.w10,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'CYCLE SYNC',
                      style: context.captionTiny.copyWith(color: colors.textMuted, letterSpacing: 0.8, fontWeight: FontWeight.w600),
                    ),
                    Gap.h2,
                    Text(title, style: context.bodyBold.copyWith(height: 1.2)),
                    if (description.isNotEmpty) ...[
                      Gap.h3,
                      Text(
                        description,
                        softWrap: true,
                        style: context.caption.copyWith(fontSize: 14.w, color: colors.textSecondary, height: 1.3),
                      ),
                    ],
                    if (tags.isNotEmpty) ...[
                      Gap.h8,
                      Wrap(
                        spacing: AppSizes.p6,
                        runSpacing: AppSizes.p6,
                        children: [
                          for (final tag in tags)
                            Container(
                              padding: EdgeInsets.symmetric(horizontal: AppSizes.p8, vertical: AppSizes.p4),
                              decoration: BoxDecoration(color: colors.elevatedSurface, borderRadius: BorderRadius.circular(AppSizes.r100)),
                              child: Text(tag.text, style: context.captionTiny.copyWith(color: colors.textSecondary)),
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
