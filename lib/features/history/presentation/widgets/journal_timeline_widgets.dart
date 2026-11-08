import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:gutgood/core/constants/app_icons.dart';
import 'package:gutgood/core/constants/app_sizes.dart';
import 'package:gutgood/core/constants/app_strings.dart';
import 'package:gutgood/core/models/journal/journal_entry.dart';
import 'package:gutgood/core/models/scans/scanner_mode.dart';
import 'package:gutgood/core/theme/app_color_scheme.dart';
import 'package:gutgood/core/theme/app_palette.dart';
import 'package:gutgood/core/theme/app_text_styles.dart';
import 'package:gutgood/core/utils/date_formatter.dart';
import 'package:gutgood/core/utils/extensions.dart';
import 'package:gutgood/core/utils/gut_score_utils.dart';
import 'package:gutgood/core/utils/image_utils.dart';
import 'package:gutgood/core/utils/insight_pattern_visuals.dart';
import 'package:gutgood/core/utils/responsive.dart';
import 'package:gutgood/core/widgets/app_pill_tab_bar.dart';
import 'package:gutgood/features/history/presentation/providers/history_notifier.dart';
import 'package:provider/provider.dart';

class JournalFilterBar extends StatelessWidget {
  const JournalFilterBar({super.key, required this.selectedFilter, required this.onFilterChanged});

  static const _visibleFilters = [
    HistoryFilter.all,
    HistoryFilter.scans,
    if (ScannerFeatureFlags.barcodeScanningEnabled) HistoryFilter.barcode,
    HistoryFilter.label,
    HistoryFilter.menu,
    HistoryFilter.meals,
    HistoryFilter.body,
  ];

  final HistoryFilter selectedFilter;
  final ValueChanged<HistoryFilter> onFilterChanged;

  String _filterLabel(HistoryFilter filter) {
    switch (filter) {
      case HistoryFilter.all:
        return 'All';
      case HistoryFilter.scans:
        return 'Scans';
      case HistoryFilter.barcode:
        return 'Barcode';
      case HistoryFilter.label:
        return 'Label';
      case HistoryFilter.menu:
        return 'Menu';
      case HistoryFilter.meals:
        return 'Meals';
      case HistoryFilter.body:
        return 'Body & Symptoms';
    }
  }

  @override
  Widget build(BuildContext context) => AppPillTabBar(
    tabs: _visibleFilters.map(_filterLabel).toList(growable: false),
    selectedTab: _filterLabel(selectedFilter),
    padding: EdgeInsets.fromLTRB(16.w, 0, 16.w, 4.w),
    onChanged: (label) {
      for (final filter in _visibleFilters) {
        if (_filterLabel(filter) == label) {
          onFilterChanged(filter);
          break;
        }
      }
    },
  );
}

class JournalTimelineEntry extends StatelessWidget {
  const JournalTimelineEntry({super.key, required this.entry, required this.isFirst, required this.isLast, this.onTap});

  final JournalEntry entry;
  final bool isFirst;
  final bool isLast;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => IntrinsicHeight(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Gap.w8,
        // Timeline Column
        SizedBox(
          width: 60,
          child: Column(
            children: [
              Text(DateFormatter.formatTime(entry.createdAt), style: context.captionBold.copyWith(color: context.appColorScheme.textSecondary)),
              Gap.h14,
              Expanded(
                child: Stack(
                  alignment: Alignment.topCenter,
                  children: [
                    if (!isLast) Container(width: 2, margin: const EdgeInsets.only(top: 36), color: context.appColorScheme.borderSubtle),
                    _buildIcon(context),
                  ],
                ),
              ),
            ],
          ),
        ),

        // Card Column
        Expanded(
          child: Padding(
            padding: EdgeInsets.only(bottom: AppSizes.p16, right: AppSizes.p16),
            child: _buildCard(context),
          ),
        ),
      ],
    ),
  );

  Widget _buildIcon(BuildContext context) {
    IconData icon;
    Color color;
    Color bgColor;

    switch (entry.type) {
      case JournalEntryType.scan:
        final scan = entry.scan!;
        final category = scan.category?.toLowerCase() ?? '';
        final source = scan.source?.toLowerCase() ?? '';

        if (category == 'label' || source == 'label') {
          icon = AppIcons.fileText;
          color = AppPalette.blue;
        } else if (category == 'menu' || source == 'menu') {
          icon = AppIcons.bookOpen;
          color = AppPalette.orange;
        } else {
          final isBarcode = source == 'barcode';
          icon = isBarcode ? AppIcons.barcode : AppIcons.scan;
          color = isBarcode ? AppPalette.purple : AppPalette.green500;
        }
        bgColor = color.withAlpha(26);
        break;
      case JournalEntryType.meal:
        icon = AppIcons.utensils;
        color = AppPalette.orange;
        bgColor = color.withAlpha(26);
        break;
      case JournalEntryType.symptom:
        icon = AppIcons.heartPulse;
        color = AppPalette.pink;
        bgColor = color.withAlpha(26);
        break;
    }

    return Container(
      width: 30,
      height: 30,
      decoration: BoxDecoration(color: bgColor, shape: BoxShape.circle),
      child: Icon(icon, color: color, size: 18),
    );
  }

  Widget _buildCard(BuildContext context) {
    var title = '';
    String? type;
    String? imageUrl;
    String? foodImageKeyword;
    Widget? trailing;
    Color? typeColor;
    InsightPatternVisual? symptomVisual;

    var fallbackIcon = AppIcons.salad;

    switch (entry.type) {
      case JournalEntryType.scan:
        final scan = entry.scan!;
        final category = scan.category?.toLowerCase() ?? '';
        final scanSource = scan.source?.toLowerCase() ?? '';

        title = scan.productName;
        // Never use the captured barcode photo as a product thumbnail. Use
        // the catalog's food photo, then resolve a food image by product name.
        final isBarcodeScan = scan.isBarcodeScan;
        imageUrl = scan.displayImageUrl ?? (isBarcodeScan ? null : scan.userImageUrl?.trim());
        if (isBarcodeScan && scan.productName.trim().isNotEmpty) foodImageKeyword = scan.productName.trim();

        if (category == 'label' || scanSource == 'label') {
          type = AppStrings.labelAudit;
          typeColor = AppPalette.blue;
          trailing = null; // No score for labels usually
          fallbackIcon = AppIcons.fileText;
        } else if (category == 'menu' || scanSource == 'menu') {
          type = AppStrings.menuGuide;
          typeColor = AppPalette.orange;
          trailing = null;
          fallbackIcon = AppIcons.bookOpen;
        } else {
          type = scan.source == 'barcode' ? AppStrings.barcodeScan : AppStrings.foodScan;
          typeColor = scan.source == 'barcode' ? AppPalette.purple : AppPalette.green500;
          trailing = _ScoreBadge(
            score: scan.score,
            scoreAvailable: scan.scoreAvailable,
          );
          fallbackIcon = scan.source == 'barcode' ? AppIcons.barcode : AppIcons.scan;
        }
        break;
      case JournalEntryType.meal:
        final meal = entry.meal!;
        title = meal.items.isNotEmpty ? meal.items.first : (meal.mealType ?? AppStrings.meal);
        final linkedScan = context
            .read<HistoryNotifier>()
            .allScans
            .where((scan) => meal.representsScanId(scan.scanId))
            .firstOrNull;
        final isBarcodeMeal = linkedScan?.isBarcodeScan == true ||
            (meal.source?.toLowerCase().contains('barcode') ?? false) ||
            (meal.scanCategory?.toLowerCase().contains('barcode') ?? false);
        final isSwapMeal = meal.source?.toLowerCase() == 'swap';
        type = isSwapMeal ? 'Meal logged' : AppStrings.meal;
        if (isBarcodeMeal) {
          // The saved meal photo can be the barcode capture; prefer the linked
          // product photo and resolve by food name if the catalog has none.
          imageUrl = linkedScan?.displayImageUrl;
          foodImageKeyword = title.trim().isNotEmpty ? title.trim() : linkedScan?.productName;
        } else {
          imageUrl = meal.photoUrl?.trim().isNotEmpty == true
              ? meal.photoUrl!.trim()
              : (linkedScan?.displayImageUrl ?? linkedScan?.userImageUrl);
        }
        typeColor = isSwapMeal ? AppPalette.green500 : AppPalette.orange;
        fallbackIcon = AppIcons.utensils;
        break;
      case JournalEntryType.symptom:
        final symptom = entry.symptom!;
        final visual = insightPatternVisual(symptom.symptom);
        title = 'Felt ${symptom.symptom.toLowerCase()}';
        type = AppStrings.bodySignal;
        symptomVisual = visual;
        typeColor = visual.accent;
        trailing = null;
        break;
    }

    final imageSize = AppSizes.p64;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final symptomBackground = symptomVisual == null
        ? context.appColorScheme.errorSubtle
        : isDark
        ? Color.alphaBlend(
            symptomVisual.accent.withValues(alpha: 0.18),
            context.appColorScheme.cardBackground,
          )
        : symptomVisual.background;

    return Semantics(
      button: onTap != null,
      enabled: onTap != null,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: EdgeInsets.all(AppSizes.p4),
          decoration: BoxDecoration(
            color: context.appColorScheme.cardBackground,
            borderRadius: BorderRadius.circular(AppSizes.r18),
            border: Border.all(color: context.appColorScheme.borderSubtle),
            boxShadow: [BoxShadow(color: AppPalette.black.withAlpha(3), blurRadius: 10, offset: const Offset(0, 4))],
          ),
          child: Row(
            children: [
              // Shared insight-pattern artwork for symptom journal entries.
              if (entry.type == JournalEntryType.symptom)
                Container(
                  width: imageSize,
                  height: imageSize,
                  decoration: BoxDecoration(
                    color: symptomBackground,
                    borderRadius: BorderRadius.circular(AppSizes.r12),
                  ),
                  alignment: Alignment.center,
                  child: Image.asset(
                    symptomVisual!.iconAsset,
                    width: 46,
                    height: 46,
                    fit: BoxFit.contain,
                  ),
                )
              else if (foodImageKeyword != null)
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppSizes.r12),
                  child: DynamicFoodImage(
                    keyword: foodImageKeyword,
                    imageUrl: imageUrl,
                    width: imageSize,
                    height: imageSize,
                    fit: BoxFit.cover,
                    placeholder: Container(color: context.appColorScheme.borderSubtle),
                    errorWidget: imageUrl != null
                        ? DynamicFoodImage(
                            keyword: foodImageKeyword,
                            width: imageSize,
                            height: imageSize,
                            fit: BoxFit.cover,
                            placeholder: Container(color: context.appColorScheme.borderSubtle),
                            errorWidget: Container(
                              color: context.appColorScheme.borderSubtle,
                              child: Icon(AppIcons.salad, color: context.appColorScheme.textPrimary, size: 20),
                            ),
                          )
                        : Container(
                            color: context.appColorScheme.borderSubtle,
                            child: Icon(AppIcons.salad, color: context.appColorScheme.textPrimary, size: 20),
                          ),
                  ),
                )
              else if (imageUrl != null)
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppSizes.r12),
                  child: CachedNetworkImage(
                    imageUrl: imageUrl,
                    width: imageSize,
                    height: imageSize,
                    fit: BoxFit.cover,
                    placeholder: (context, url) => Container(color: context.appColorScheme.borderSubtle),
                    errorWidget: (context, url, error) => Container(
                      color: context.appColorScheme.borderSubtle,
                      child: Icon(fallbackIcon, color: context.appColorScheme.textPrimary, size: 20),
                    ),
                  ),
                )
              else
                Container(
                  width: imageSize,
                  height: imageSize,
                  decoration: BoxDecoration(color: context.appColorScheme.borderSubtle, borderRadius: BorderRadius.circular(AppSizes.r12)),
                  child: Icon(fallbackIcon, color: context.appColorScheme.textPrimary, size: 20),
                ),
              Gap.w8,

              // Text Content
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title.capitalizeFirst(),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.resolve(AppTextRole.bodySmall, weight: AppTextWeight.semibold),
                      softWrap: true,
                    ),
                    Gap.h2,
                    Text(
                      type,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.resolve(AppTextRole.caption, weight: AppTextWeight.medium).copyWith(color: typeColor),
                    ),
                  ],
                ),
              ),

              // Trailing Section
              if (trailing != null) ...[Gap.w8, trailing],
            ],
          ),
        ),
      ),
    );
  }

}

class _ScoreBadge extends StatelessWidget {
  const _ScoreBadge({
    required this.score,
    required this.scoreAvailable,
  });
  final int score;
  final bool scoreAvailable;

  @override
  Widget build(BuildContext context) {
    final band = GutScoreBand.fromScore(score);
    final color = scoreAvailable ? band.color : context.appColorScheme.textMuted;

    return Container(
      width: AppSizes.p64,
      height: AppSizes.p64,
      padding: EdgeInsets.symmetric(horizontal: AppSizes.p4, vertical: AppSizes.p6),
      decoration: BoxDecoration(
        color: color.withAlpha(26),
        borderRadius: BorderRadius.circular(AppSizes.r12),
        border: Border.all(color: color.withAlpha(64)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            scoreAvailable
                ? '$score'
                : '—',
            style: context.bodyBold.copyWith(color: color),
          ),
          Text(
            scoreAvailable
                ? band.label
                : 'Unavailable',
            maxLines: 1,
            style: context.captionTiny.copyWith(fontSize: 8, color: color, fontWeight: AppTextWeight.semibold.fontWeight),
          ),
        ],
      ),
    );
  }
}
