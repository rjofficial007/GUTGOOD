import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:gutgood/core/constants/app_icons.dart';
import 'package:gutgood/core/constants/app_sizes.dart';
import 'package:gutgood/core/constants/app_strings.dart';
import 'package:gutgood/core/models/journal/journal_entry.dart';
import 'package:gutgood/core/theme/app_color_scheme.dart';
import 'package:gutgood/core/theme/app_palette.dart';
import 'package:gutgood/core/theme/app_text_styles.dart';
import 'package:gutgood/core/utils/date_formatter.dart';
import 'package:gutgood/core/utils/extensions.dart';
import 'package:gutgood/core/utils/gut_score_utils.dart';
import 'package:gutgood/core/utils/responsive.dart';
import 'package:gutgood/core/widgets/app_pill_tab_bar.dart';
import 'package:gutgood/features/history/presentation/providers/history_notifier.dart';

class JournalFilterBar extends StatelessWidget {
  const JournalFilterBar({super.key, required this.selectedFilter, required this.onFilterChanged});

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
    tabs: HistoryFilter.values.map(_filterLabel).toList(growable: false),
    selectedTab: _filterLabel(selectedFilter),
    padding: EdgeInsets.fromLTRB(16.w, 0, 16.w, 4.w),
    onChanged: (label) {
      for (final filter in HistoryFilter.values) {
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
    Widget? trailing;
    Color? typeColor;

    var fallbackIcon = AppIcons.salad;

    switch (entry.type) {
      case JournalEntryType.scan:
        final scan = entry.scan!;
        final category = scan.category?.toLowerCase() ?? '';
        final scanSource = scan.source?.toLowerCase() ?? '';

        title = scan.productName;
        // Match the image shown in chat and the scan result: barcode scans
        // prefer the Open Food Facts product photo, while food-photo scans
        // prefer the user's uploaded image. Keep the captured image as a
        // fallback when the preferred image is unavailable.
        imageUrl = scan.displayImageUrl ?? scan.userImageUrl;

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
        final isSwapMeal = meal.source?.toLowerCase() == 'swap';
        type = isSwapMeal ? 'Meal logged' : AppStrings.meal;
        imageUrl = meal.photoUrl;
        typeColor = isSwapMeal ? AppPalette.green500 : AppPalette.orange;
        fallbackIcon = AppIcons.utensils;
        break;
      case JournalEntryType.symptom:
        final symptom = entry.symptom!;
        title = 'Felt ${symptom.symptom.toLowerCase()}';
        type = AppStrings.bodySignal;
        typeColor = AppPalette.pink;
        trailing = null; // Removed chevron until detail screen is implemented
        break;
    }

    final imageSize = AppSizes.p64;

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
              // Image/Emoji placeholder
              if (entry.type == JournalEntryType.symptom)
                Container(
                  width: imageSize,
                  height: imageSize,
                  decoration: BoxDecoration(color: context.appColorScheme.errorSubtle, borderRadius: BorderRadius.circular(AppSizes.r12)),
                  child: Center(child: Text(_getSymptomEmoji(entry.symptom?.symptom), style: AppTextStyles.resolve(AppTextRole.metricSmall))),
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

  String _getSymptomEmoji(String? symptom) {
    if (symptom == null) return '😐';
    final s = symptom.toLowerCase();

    // Key Pattern Symptoms
    if (s.contains('bloat')) return '😫';
    if (s.contains('energ')) return '⚡';
    if (s.contains('headache')) return '🤕';
    if (s.contains('digest')) return '🔄';
    if (s.contains('full')) return '🫃';
    if (s.contains('sleep')) return '😴';

    // Additional Triggers & Symptoms
    if (s.contains('gas')) return '💨';
    if (s.contains('fatigue')) return '🪫';
    if (s.contains('pain') || s.contains('cramp')) return '😣';
    if (s.contains('skin')) return '✨';
    if (s.contains('mood')) return '😊';

    return '😐';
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
