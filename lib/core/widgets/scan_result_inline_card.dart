import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:gutgood/core/constants/app_icons.dart';
import 'package:gutgood/core/constants/app_sizes.dart';
import 'package:gutgood/core/constants/app_strings.dart';
import 'package:gutgood/core/models/scans/scan_result.dart';
import 'package:gutgood/core/theme/app_color_scheme.dart';
import 'package:gutgood/core/theme/app_text_styles.dart';
import 'package:gutgood/core/utils/extensions.dart';
import 'package:gutgood/core/utils/gut_score_utils.dart';
import 'package:gutgood/core/utils/responsive.dart';
import 'package:gutgood/core/widgets/widgets.dart';

class ScanResultInlineCard extends StatelessWidget {
  const ScanResultInlineCard({super.key, required this.scanData, this.onViewFullReport, this.isEmbedded = false});

  final ScanResult scanData;
  final VoidCallback? onViewFullReport;
  final bool isEmbedded;

  bool get _isLabelScan =>
      (scanData.category?.toLowerCase().contains('label') ?? false) ||
      (scanData.source?.toLowerCase().contains('label') ?? false);

  bool get _isMenuScan =>
      (scanData.category?.toLowerCase().contains('menu') ?? false) ||
      (scanData.source?.toLowerCase().contains('menu') ?? false);

  bool get _showsGutScore =>
      scanData.scoreAvailable && !_isLabelScan && !_isMenuScan;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.appColorScheme;

    if (isEmbedded) return _buildCompactChatCard(context);

    final impactColor = scanData.impactType == ImpactType.positive
        ? colorScheme.success
        : scanData.impactType == ImpactType.neutral
        ? colorScheme.warning
        : colorScheme.error;

    return Container(
      margin: EdgeInsets.only(bottom: AppSizes.p24, right: AppSizes.p16),
      decoration: BoxDecoration(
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
          FooterActionButton(label: AppStrings.viewFullReport, onTap: onViewFullReport),
        ],
      ),
    );
  }

  Widget _buildCompactChatCard(BuildContext context) {
    final colorScheme = context.appColorScheme;
    final scoreBand = GutScoreBand.fromScore(scanData.score);
    final borderRadius = BorderRadius.circular(AppSizes.r20);

    return Semantics(
      button: true,
      label: 'View full report for ${scanData.productName}',
      enabled: onViewFullReport != null,
      onTap: onViewFullReport,
      excludeSemantics: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colorScheme.cardBackground,
          borderRadius: borderRadius,
          border: Border.all(color: colorScheme.border),
          boxShadow: [BoxShadow(color: colorScheme.surfaceSubtle, blurRadius: 8, offset: const Offset(0, 2))],
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: borderRadius,
          child: InkWell(
            onTap: onViewFullReport,
            borderRadius: borderRadius,
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: Row(
                children: [
                  SizedBox.square(
                    dimension: 64,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(AppSizes.r14),
                      child: _buildCompactProductImage(colorScheme),
                    ),
                  ),
                  Gap.w10,
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(scanData.productName.capitalizeFirst(), maxLines: 2, overflow: TextOverflow.ellipsis, style: context.bodyBold.copyWith(height: 1.2)),
                        if (_showsGutScore) ...[
                          Gap.h4,
                          Text.rich(
                            TextSpan(
                              style: context.caption.copyWith(color: scoreBand.color),
                              children: [
                                TextSpan(
                                  text: '${scanData.score} ',
                                  style: context.captionBold.copyWith(
                                    color: scoreBand.color,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                TextSpan(
                                  text: scoreBand.label,
                                  style: context.caption.copyWith(
                                    color: scoreBand.color,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  Gap.w8,
                  Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(color: colorScheme.textPrimary, borderRadius: BorderRadius.circular(AppSizes.r14)),
                    alignment: Alignment.center,
                    child: Icon(AppIcons.arrowRight, size: 18, color: colorScheme.cardBackground),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCompactProductImage(AppColorScheme colorScheme) {
    final productImageUrl = scanData.displayImageUrl?.trim();
    final capturedBarcodeImageUrl = scanData.isBarcodeScan
        ? scanData.userImageUrl?.trim()
        : null;
    final capturedFallbackUrl = capturedBarcodeImageUrl?.isNotEmpty == true &&
            capturedBarcodeImageUrl != productImageUrl
        ? capturedBarcodeImageUrl
        : null;

    Widget capturedFallback() {
      if (capturedFallbackUrl == null) {
        return _buildImagePlaceholder(colorScheme);
      }
      return CachedNetworkImage(
        imageUrl: capturedFallbackUrl,
        fit: BoxFit.cover,
        placeholder: (_, _) => _buildImagePlaceholder(colorScheme),
        errorWidget: (_, _, _) => _buildImagePlaceholder(colorScheme),
      );
    }

    if (productImageUrl?.isNotEmpty != true) return capturedFallback();

    return CachedNetworkImage(
      imageUrl: productImageUrl!,
      fit: BoxFit.cover,
      placeholder: (_, _) => _buildImagePlaceholder(colorScheme),
      errorWidget: (_, _, _) => capturedFallback(),
    );
  }

  Widget _buildImagePlaceholder(AppColorScheme colorScheme) => ColoredBox(
    color: colorScheme.elevatedSurface,
    child: Center(child: Icon(AppIcons.image, color: colorScheme.textMuted, size: 20)),
  );

  Widget _buildHeader(BuildContext context, Color impactColor) {
    final colorScheme = context.appColorScheme;
    final displayImgUrl = scanData.displayImageUrl;

    return Padding(
      padding: EdgeInsets.all(AppSizes.p20),
      child: Row(
        children: [
          Container(
            width: 56.0.w,
            height: 56.0.h,
            decoration: BoxDecoration(
              color: colorScheme.elevatedSurface,
              borderRadius: BorderRadius.circular(AppSizes.r12),
              boxShadow: [BoxShadow(color: colorScheme.surfaceSubtle, blurRadius: 10, offset: const Offset(0, 4))],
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
                Text(scanData.productName.capitalizeFirst(), softWrap: true, style: context.labelBold.copyWith(color: colorScheme.textPrimary, height: 1.2)),
                if (scanData.brand.trim().isNotEmpty) ...[Gap.h2, Text(scanData.brand.capitalizeFirst(), style: context.captionTiny.copyWith(color: colorScheme.textMuted))],
                Gap.h8,
                Wrap(
                  spacing: AppSizes.p6,
                  runSpacing: AppSizes.p4,
                  children: [
                    if (_showsGutScore)
                      RichText(
                        text: TextSpan(
                          style: context.captionTiny.copyWith(color: colorScheme.textMuted),
                          children: [TextSpan(text: scanData.score.toString(), style: context.captionBold)],
                        ),
                      ),
                    if (scanData.nutriscore != null)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                        decoration: BoxDecoration(color: colorScheme.elevatedSurface, borderRadius: BorderRadius.circular(AppSizes.r8)),
                        child: RichText(
                          text: TextSpan(
                            style: context.captionTiny.copyWith(color: colorScheme.textMuted),
                            children: [
                              const TextSpan(text: '${AppStrings.nutriScore}  '),
                              TextSpan(
                                text: scanData.nutriscore,
                                style: context.captionBold.copyWith(color: colorScheme.textPrimary),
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
