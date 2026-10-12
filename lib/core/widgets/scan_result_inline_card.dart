import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:gutgood/core/constants/app_sizes.dart';
import 'package:gutgood/core/constants/app_strings.dart';
import 'package:gutgood/core/models/scans/scan_result.dart';
import 'package:gutgood/core/theme/app_color_scheme.dart';
import 'package:gutgood/core/theme/app_text_styles.dart';
import 'package:gutgood/core/utils/extensions.dart';
import 'package:gutgood/core/utils/responsive.dart';
import 'package:gutgood/core/widgets/widgets.dart';

class ScanResultInlineCard extends StatelessWidget {
  const ScanResultInlineCard({super.key, required this.scanData, this.onViewFullReport, this.isEmbedded = false});

  final ScanResult scanData;
  final VoidCallback? onViewFullReport;
  final bool isEmbedded;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.appColorScheme;

    final impactColor = scanData.impactType == ImpactType.positive
        ? colorScheme.success
        : scanData.impactType == ImpactType.neutral
        ? colorScheme.warning
        : colorScheme.error;

    return Container(
      margin: isEmbedded ? EdgeInsets.zero : EdgeInsets.only(bottom: AppSizes.p24, right: AppSizes.p16),
      decoration: isEmbedded
          ? null
          : BoxDecoration(
              color: colorScheme.cardBackground,
              borderRadius: BorderRadius.only(
                topLeft: const Radius.circular(4),
                topRight: Radius.circular(AppSizes.r32),
                bottomLeft: Radius.circular(AppSizes.r32),
                bottomRight: Radius.circular(AppSizes.r32),
              ),
              border: Border.all(color: colorScheme.borderSubtle),
              boxShadow: [BoxShadow(color: colorScheme.surfaceSubtle, blurRadius: 20, offset: const Offset(0, 8))],
            ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildHeader(context, impactColor),
          // _buildAnalysisSection(context, ingredients),
          // _buildLikelyImpact(context),
          // if (cycleEnabled) _buildCycleInsight(context),
          FooterActionButton(label: AppStrings.viewFullReport, onTap: onViewFullReport, isEmbedded: isEmbedded),
        ],
      ),
    );
  }

  Widget _buildHeader(BuildContext context, Color impactColor) {
    final colorScheme = context.appColorScheme;
    final displayImgUrl = scanData.displayImageUrl;

    return Padding(
      padding: isEmbedded ? const EdgeInsets.only(bottom: 4) : EdgeInsets.all(AppSizes.p20),
      child: Row(
        children: [
          Container(
            width: 56.0.w,
            height: 56.0.h,
            decoration: BoxDecoration(
              color: colorScheme.elevatedSurface,
              borderRadius: BorderRadius.circular(AppSizes.r12),
              border: isEmbedded ? Border.all(color: colorScheme.border.withAlpha(77)) : null,
              boxShadow: isEmbedded ? null : [BoxShadow(color: colorScheme.surfaceSubtle, blurRadius: 10, offset: const Offset(0, 4))],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppSizes.r12),
              child: displayImgUrl == null
                  ? Center(child: Icon(Icons.image_outlined, color: colorScheme.textMuted, size: 20))
                  : CachedNetworkImage(
                      imageUrl: displayImgUrl,
                      width: 56.0.w,
                      height: 56.0.h,
                      fit: BoxFit.cover,
                      placeholder: (_, _) => Center(child: Icon(Icons.image_outlined, color: colorScheme.textMuted, size: 20)),
                      errorWidget: (_, _, _) => Center(child: Icon(Icons.image_outlined, color: colorScheme.textMuted, size: 20)),
                    ),
            ),
          ),

          Gap.w10,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(scanData.productName.capitalizeFirst(), softWrap: true, style: context.bodyBold.copyWith(color: colorScheme.textPrimary, height: 1.2)),
                if (scanData.brand.trim().isNotEmpty) ...[Gap.h2, Text(scanData.brand.capitalizeFirst(), style: context.caption.copyWith(color: colorScheme.textMuted))],
                Gap.h8,
                Wrap(
                  spacing: AppSizes.p6,
                  runSpacing: AppSizes.p4,
                  children: [
                    RichText(
                      text: TextSpan(
                        style: context.caption.copyWith(color: colorScheme.textMuted),
                        children: [TextSpan(text: scanData.score.toString(), style: context.labelBold)],
                      ),
                    ),
                    if (scanData.nutriscore != null)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                        decoration: BoxDecoration(color: colorScheme.elevatedSurface, borderRadius: BorderRadius.circular(AppSizes.r8)),
                        child: RichText(
                          text: TextSpan(
                            style: context.caption.copyWith(color: colorScheme.textMuted),
                            children: [
                              const TextSpan(text: '${AppStrings.nutriScore}  '),
                              TextSpan(
                                text: scanData.nutriscore,
                                style: context.labelBold.copyWith(color: colorScheme.textPrimary),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
