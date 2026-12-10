import 'package:gutgood/core/constants/app_icons.dart';
import 'package:gutgood/core/constants/app_sizes.dart';
import 'package:gutgood/core/constants/app_strings.dart';
import 'package:gutgood/core/theme/app_color_scheme.dart';
import 'package:gutgood/core/theme/app_text_styles.dart';
import 'package:gutgood/core/utils/extensions.dart';
import 'package:gutgood/core/utils/image_utils.dart';
import 'package:gutgood/core/utils/responsive.dart';
import 'package:material_ui/material_ui.dart';

class SwapCard extends StatelessWidget {
  const SwapCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.imageKeyword,
    this.imageUrl,
    required this.tag,
    required this.cardHeight,
    this.benefitTags = const [],
    this.badge,
    this.isBlackBadge = false,
    this.width,
    this.imageHeight,
  });
  final String title;
  final String subtitle;
  final String imageKeyword;
  final String? imageUrl;
  final String tag;
  final List<String> benefitTags;
  final String? badge;
  final bool isBlackBadge;
  final double? width;
  final double? imageHeight;
  final double cardHeight;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.appColorScheme;
    final cardWidth = width ?? 160.0.w;
    final badgeText = badge?.trim();
    final hasDisplayableBadge = badgeText?.isNotEmpty == true && badgeText!.toLowerCase() != 'string';
    const tagText = AppStrings.viewDetails;
    const hasDisplayableTag = true;

    final badgeKey = hasDisplayableBadge ? badgeText.toLowerCase().replaceAll(RegExp('[^a-z0-9]'), '') : '';
    final seenKeys = <String>{if (badgeKey.isNotEmpty) badgeKey};

    final visibleBenefitTags = <String>[];
    for (final benefit in benefitTags) {
      final clean = benefit.trim();
      if (clean.isEmpty || clean.toLowerCase() == 'string') continue;
      final key = clean.toLowerCase().replaceAll(RegExp('[^a-z0-9]'), '');
      if (seenKeys.add(key)) {
        visibleBenefitTags.add(clean);
      }
      if (visibleBenefitTags.length >= 3) break;
    }

    return Container(
      width: cardWidth,
      height: cardHeight,
      decoration: BoxDecoration(
        color: colorScheme.cardBackground,
        borderRadius: BorderRadius.circular(AppSizes.r20),
        border: Border.all(color: colorScheme.borderSubtle),
        boxShadow: [BoxShadow(color: colorScheme.surfaceSubtle, blurRadius: 15, offset: const Offset(0, 6))],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Image Area with the card badge and benefit tags.
          ClipRRect(
            borderRadius: BorderRadius.vertical(top: Radius.circular(AppSizes.r20)),
            child: Stack(
              children: [
                Container(
                  height: imageHeight ?? 110.0.h,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: colorScheme.elevatedSurface,
                    border: Border(bottom: BorderSide(color: colorScheme.border.withAlpha(77))),
                  ),
                  child: DynamicFoodImage(
                    keyword: imageKeyword,
                    imageUrl: imageUrl,
                    width: double.infinity,
                    height: imageHeight ?? 110.0.h,
                    fit: BoxFit.cover,
                    placeholder: Center(child: Icon(AppIcons.image, color: colorScheme.textMuted, size: 20)),
                    errorWidget: Center(child: Icon(AppIcons.image, color: colorScheme.textMuted, size: 20)),
                  ),
                ),
                if (hasDisplayableBadge || visibleBenefitTags.isNotEmpty)
                  Positioned(
                    top: 8,
                    left: 8,
                    right: 8,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (hasDisplayableBadge)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(color: colorScheme.textPrimary, borderRadius: BorderRadius.circular(50)),
                            child: Text(badgeText.toUpperCase(), style: context.captionTiny.copyWith(color: colorScheme.cardBackground)),
                          ),
                        if (visibleBenefitTags.isNotEmpty) ...[
                          if (hasDisplayableBadge) Gap.h4,
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: visibleBenefitTags
                                .map(
                                  (benefit) => Padding(
                                    padding: const EdgeInsets.only(bottom: 4),
                                    child: Container(
                                      constraints: BoxConstraints(maxWidth: cardWidth - AppSizes.p24),
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                      decoration: BoxDecoration(color: Colors.black.withAlpha(220), borderRadius: BorderRadius.circular(50)),
                                      child: Text(
                                        benefit.capitalizeFirst(),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: context.captionTiny.copyWith(color: Colors.white, height: 1.2),
                                      ),
                                    ),
                                  ),
                                )
                                .toList(),
                          ),
                        ],
                      ],
                    ),
                  ),
              ],
            ),
          ),

          Expanded(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: AppSizes.p12, vertical: AppSizes.p8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title.capitalizeFirst(), maxLines: 1, overflow: TextOverflow.ellipsis, style: context.labelBold.copyWith(height: 1.25)),
                  Gap.h2,
                  Text(
                    subtitle.capitalizeFirst(),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: context.label.copyWith(color: colorScheme.textSecondary, height: 1.35),
                  ),
                  const Spacer(),
                  if (hasDisplayableTag)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
                      decoration: BoxDecoration(
                        color: colorScheme.cardBackground,
                        borderRadius: BorderRadius.circular(50),
                        border: Border.all(color: colorScheme.border, width: 1.2),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Flexible(
                            child: Text(
                              tagText,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: context.captionBold.copyWith(color: colorScheme.textPrimary, height: 1.25),
                            ),
                          ),
                          Gap.w6,
                          Icon(AppIcons.arrowRight, size: 12.w, color: colorScheme.textPrimary),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
