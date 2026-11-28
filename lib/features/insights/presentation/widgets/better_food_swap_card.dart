import 'package:gutgood/core/constants/app_icons.dart';
import 'package:gutgood/core/constants/app_sizes.dart';
import 'package:gutgood/core/models/insights/food_swap.dart';
import 'package:gutgood/core/theme/app_color_scheme.dart';
import 'package:gutgood/core/theme/app_palette.dart';
import 'package:gutgood/core/theme/app_text_styles.dart';
import 'package:gutgood/core/utils/image_utils.dart';
import 'package:gutgood/core/utils/responsive.dart';
import 'package:gutgood/features/insights/presentation/pages/swap_detail_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shimmer/shimmer.dart';

/// Shared food-swap presentation used in the Insights feed and detail screen.
class BetterFoodSwapCard extends StatelessWidget {
  const BetterFoodSwapCard({super.key, required this.swap, this.showDetails = false});

  final FoodSwap swap;
  final bool showDetails;

  @override
  Widget build(BuildContext context) {
    final alternative = swap.alternatives.where((item) => item.name.trim().isNotEmpty).firstOrNull;
    if (alternative == null || swap.source.name.trim().isEmpty) return const SizedBox.shrink();

    final sourceName = _cleanFoodName(swap.source.name);
    final targetName = _cleanFoodName(alternative.name);
    final targetKeyword = alternative.imageKeyword?.trim().isNotEmpty == true ? alternative.imageKeyword!.trim() : targetName;
    final reason = alternative.reason?.trim().isNotEmpty == true
        ? alternative.reason!.trim()
        : alternative.whyBetterOption?.trim().isNotEmpty == true
        ? alternative.whyBetterOption!.trim()
        : 'A possible alternative for this food.';

    final sourceImageUrl = swap.source.effectiveImageUrl;

    Widget foodTile({required String keyword, required String? imageUrl, required String name, required String label, required bool recommended}) => ClipRRect(
      borderRadius: BorderRadius.circular(14.w),
      child: AspectRatio(
        aspectRatio: 1.45,
        child: Stack(
          fit: StackFit.expand,
          children: [
            DynamicFoodImage(
              keyword: keyword,
              imageUrl: imageUrl,
              fit: BoxFit.cover,
              placeholder: Shimmer.fromColors(
                baseColor: AppPalette.shimmerBase(context),
                highlightColor: AppPalette.shimmerHighlight(context),
                child: Container(color: AppPalette.shimmerBase(context)),
              ),
              errorWidget: ColoredBox(
                color: context.appColorScheme.elevatedSurface,
                child: Center(
                  child: Icon(AppIcons.utensils, color: context.appColorScheme.textMuted, size: 22.w),
                ),
              ),
            ),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x16000000), Color(0xCC000000)], stops: [0.2, 1]),
              ),
            ),
            Positioned(
              left: 8.w,
              right: 7.w,
              bottom: 8.w,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 2.w),
                    decoration: BoxDecoration(color: recommended ? const Color(0xFFC9FF3B) : Colors.black.withValues(alpha: 0.74), borderRadius: BorderRadius.circular(100.w)),
                    child: Text(
                      label,
                      style: AppTextStyles.resolve(AppTextRole.caption, weight: AppTextWeight.bold).copyWith(color: recommended ? const Color(0xFF11111A) : Colors.white, fontSize: 10),
                    ),
                  ),
                  Gap.h4,
                  Text(
                    name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.resolve(AppTextRole.bodySmall, weight: AppTextWeight.bold).copyWith(color: Colors.white, height: 1.2),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );

    final pair = Row(
      children: [
        Expanded(
          child: foodTile(keyword: sourceName, imageUrl: sourceImageUrl, name: sourceName, label: 'INSTEAD OF', recommended: false),
        ),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 5.w),
          child: Container(
            width: 30.w,
            height: 30.w,
            decoration: BoxDecoration(color: context.appColorScheme.lavender, shape: BoxShape.circle),
            alignment: Alignment.center,
            child: Icon(AppIcons.arrowRight, size: 16.w, color: context.appColorScheme.textPrimary),
          ),
        ),
        Expanded(
          child: foodTile(keyword: targetKeyword, imageUrl: alternative.imageUrl, name: targetName, label: 'TRY THIS', recommended: true),
        ),
      ],
    );

    final colors = context.appColorScheme;
    final content = showDetails
        ? Container(
            width: double.infinity,
            padding: EdgeInsets.all(12.w),
            decoration: BoxDecoration(color: colors.lavender, borderRadius: BorderRadius.circular(20.w)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Better food swap',
                  style: AppTextStyles.resolve(AppTextRole.titleSmall, weight: AppTextWeight.bold).copyWith(color: colors.textPrimary),
                ),
                Gap.h2,
                Text(reason, style: AppTextStyles.resolve(AppTextRole.bodySmall, height: 1.45).copyWith(color: colors.textSecondary)),
                Gap.h8,
                pair,
              ],
            ),
          )
        : pair;

    void openSwapDetails() {
      Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => SwapDetailScreen(alternative: alternative, sourceFoodName: swap.source.name.trim()),
        ),
      );
    }

    final cardBorderRadius = BorderRadius.circular(showDetails ? 20.w : 14.w);
    return Semantics(
      button: true,
      label: 'Better food swap: $sourceName for $targetName',
      onTap: openSwapDetails,
      excludeSemantics: true,
      child: Material(
        color: Colors.transparent,
        borderRadius: cardBorderRadius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(onTap: openSwapDetails, borderRadius: cardBorderRadius, child: content),
      ),
    );
  }
}

String _cleanFoodName(String raw) {
  if (raw.trim().isEmpty) return 'Food';
  var name = raw.split(',').first.trim();
  final withIndex = name.toLowerCase().indexOf(' with ');
  if (withIndex > 0) name = name.substring(0, withIndex).trim();
  return name.isEmpty ? raw.trim() : name;
}
