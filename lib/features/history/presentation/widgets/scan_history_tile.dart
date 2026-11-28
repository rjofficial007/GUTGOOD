import 'package:cached_network_image/cached_network_image.dart';
import 'package:gutgood/core/constants/app_icons.dart';
import 'package:gutgood/core/constants/app_sizes.dart';
import 'package:gutgood/core/constants/app_strings.dart';
import 'package:gutgood/core/models/models.dart';
import 'package:gutgood/core/theme/app_color_scheme.dart';
import 'package:gutgood/core/theme/app_palette.dart';
import 'package:gutgood/core/utils/date_formatter.dart';
import 'package:gutgood/core/utils/extensions.dart';
import 'package:gutgood/core/utils/image_utils.dart';
import 'package:gutgood/core/utils/responsive.dart';
import 'package:gutgood/core/widgets/gut_score_list_tile.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shimmer/shimmer.dart';

class ScanHistoryTile extends StatelessWidget {
  const ScanHistoryTile({super.key, required this.scanResult, this.createdAt, this.userImageUrl, required this.onTap});
  final ScanResult scanResult;
  final DateTime? createdAt;
  final String? userImageUrl;
  final VoidCallback onTap;

  Widget _buildFallbackFoodIcon(BuildContext context) {
    final colors = context.appColorScheme;
    return ColoredBox(
      color: colors.elevatedSurface,
      child: Center(
        child: Icon(AppIcons.utensils, color: colors.textMuted, size: 20.w),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final displayImageUrl = scanResult.displayImageUrl ?? (scanResult.isBarcodeScan ? null : userImageUrl);

    final leadingWidget = Container(
      width: AppSizes.w52,
      height: AppSizes.w52,
      decoration: BoxDecoration(color: context.appColorScheme.cardBackground, borderRadius: BorderRadius.circular(AppSizes.r12)),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppSizes.r12),
        child: displayImageUrl != null
            ? Hero(
                tag: 'scan_image_${scanResult.barcode ?? scanResult.productName}_${createdAt?.millisecondsSinceEpoch}',
                child: CachedNetworkImage(
                  imageUrl: displayImageUrl,
                  fit: BoxFit.cover,
                  placeholder: (context, url) => Shimmer.fromColors(
                    baseColor: AppPalette.shimmerBase(context),
                    highlightColor: AppPalette.shimmerHighlight(context),
                    child: Container(color: AppPalette.white),
                  ),
                  errorWidget: (_, _, _) => _buildFallbackFoodIcon(context),
                ),
              )
            : DynamicFoodImage(
                keyword: scanResult.productName,
                fit: BoxFit.cover,
                placeholder: Shimmer.fromColors(
                  baseColor: AppPalette.shimmerBase(context),
                  highlightColor: AppPalette.shimmerHighlight(context),
                  child: Container(color: AppPalette.white),
                ),
                errorWidget: _buildFallbackFoodIcon(context),
              ),
      ),
    );

    final isLabelOrMenu = (scanResult.category?.toLowerCase().contains('label') ?? false) ||
        (scanResult.category?.toLowerCase().contains('menu') ?? false) ||
        (scanResult.source?.toLowerCase().contains('label') ?? false) ||
        (scanResult.source?.toLowerCase().contains('menu') ?? false);
    final showsScore = (scanResult.scoreAvailable || scanResult.score > 0) && !isLabelOrMenu;

    final displayTitle = () {
      final name = scanResult.productName.trim();
      if (name.isNotEmpty && name.toLowerCase() != 'meal scan' && name.toLowerCase() != 'string|null' && name.toLowerCase() != 'string') {
        return name.capitalizeFirst();
      }
      final foodType = scanResult.foodType.trim();
      if (foodType.isNotEmpty) return foodType.capitalizeFirst();
      if (scanResult.ingredients.isNotEmpty) {
        final names = scanResult.ingredients.map((i) => i.name.trim()).where((n) => n.isNotEmpty).take(3).join(', ');
        if (names.isNotEmpty) return names.capitalizeFirst();
      }
      return AppStrings.foodScan;
    }();

    final subtitleText = scanResult.brand.trim().isNotEmpty
        ? '${scanResult.brand} • ${createdAt != null ? DateFormatter.formatTime(createdAt!) : AppStrings.labelSavedItem}'
        : (createdAt != null ? DateFormatter.formatTime(createdAt!) : AppStrings.labelSavedItem);

    return GutScoreListTile(
      leading: leadingWidget,
      title: displayTitle,
      subtitle: subtitleText,
      score: scanResult.score > 0 ? scanResult.score : (scanResult.scoreAvailable ? scanResult.score : 70),
      scoreAvailable: showsScore,
      onTap: onTap,
    );
  }
}
