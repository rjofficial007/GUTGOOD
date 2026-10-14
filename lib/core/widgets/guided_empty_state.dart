import 'package:flutter/material.dart';
import 'package:gutgood/core/constants/app_icons.dart';
import 'package:gutgood/core/constants/app_sizes.dart';
import 'package:gutgood/core/theme/app_color_scheme.dart';
import 'package:gutgood/core/theme/app_text_styles.dart';
import 'package:gutgood/core/utils/responsive.dart';

/// A reusable centered empty state with an optional guidance banner.
///
/// Set [fillAvailableHeight] when placing it in a bounded screen area to center
/// the message and anchor the banner at the bottom. Leave it false in
/// scrollable content with unbounded height.
class GuidedEmptyState extends StatelessWidget {
  const GuidedEmptyState({
    super.key,
    required this.headline,
    required this.description,
    this.actionLabel,
    this.onAction,
    this.progressItems = const [],
    this.progressIsLoading = false,
    this.footerTitle,
    this.footerDescription,
    this.footerIcon = AppIcons.barChart,
    this.padding = EdgeInsets.zero,
    this.contentMaxWidth = 335,
    this.fillAvailableHeight = false,
  });

  final String headline;
  final String description;
  final String? actionLabel;
  final VoidCallback? onAction;
  final List<GuidedEmptyStateProgressItem> progressItems;
  final bool progressIsLoading;
  final String? footerTitle;
  final String? footerDescription;
  final IconData footerIcon;
  final EdgeInsetsGeometry padding;
  final double contentMaxWidth;

  /// Set true only when the parent gives this widget a bounded height.
  final bool fillAvailableHeight;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final foreground = isDark ? Colors.white : Colors.black;
    final muted = context.appColorScheme.textMuted;
    final surface = context.appColorScheme.cardBackground;

    final centeredCopy = Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: contentMaxWidth.w),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Text(
              headline,
              style: AppTextStyles.resolve(
                AppTextRole.metric30,
                display: true,
                weight: AppTextWeight.bold,
                height: 1.12,
                letterSpacing: 0,
              ).copyWith(color: foreground),
              textAlign: TextAlign.center,
            ),
            Gap.h12,
            Text(
              description,
              style: AppTextStyles.resolve(
                AppTextRole.footnote,
                display: false,
                weight: AppTextWeight.regular,
                height: 1.4,
              ).copyWith(color: foreground),
              textAlign: TextAlign.center,
            ),
            if (progressItems.isNotEmpty) ...[
              Gap.h20,
              for (var index = 0; index < progressItems.length; index++) ...[
                _GuidedEmptyStateProgress(
                  item: progressItems[index],
                  isLoading: progressIsLoading,
                ),
                if (index < progressItems.length - 1) Gap.h12,
              ],
            ],
            if (actionLabel != null && onAction != null) ...[
              Gap.h12,
              TextButton.icon(
                onPressed: onAction,
                icon: Icon(AppIcons.arrowLeft, size: 16.w),
                label: Text(actionLabel!),
                style: TextButton.styleFrom(foregroundColor: foreground),
              ),
            ],
          ],
        ),
      ),
    );

    final footer = _buildFooter(
      foreground: foreground,
      muted: muted,
      surface: surface,
    );

    return Padding(
      padding: padding,
      child: Column(
        mainAxisSize: fillAvailableHeight ? MainAxisSize.max : MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (fillAvailableHeight)
            Expanded(child: centeredCopy)
          else
            Padding(padding: EdgeInsets.symmetric(vertical: 28.w), child: centeredCopy),
          if (footer != null) ...[Gap.h20, footer],
        ],
      ),
    );
  }

  Widget? _buildFooter({
    required Color foreground,
    required Color muted,
    required Color surface,
  }) {
    if (footerTitle == null && footerDescription == null) return null;

    return Container(
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(10.w),
        border: Border.all(color: foreground),
      ),
      clipBehavior: Clip.antiAlias,
      padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.w),
      child: Row(
        children: [
          Container(
            padding: EdgeInsets.all(8.w),
            decoration: BoxDecoration(
              color: foreground,
              borderRadius: BorderRadius.circular(8.w),
            ),
            child: Icon(footerIcon, size: 16.w, color: surface),
          ),
          Gap.w10,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (footerTitle != null)
                  Text(
                    footerTitle!,
                    style: AppTextStyles.resolve(
                      AppTextRole.footnote,
                      display: false,
                      weight: AppTextWeight.bold,
                    ).copyWith(color: foreground),
                  ),
                if (footerTitle != null && footerDescription != null) Gap.h2,
                if (footerDescription != null)
                  Text(
                    footerDescription!,
                    style: AppTextStyles.resolve(
                      AppTextRole.caption2,
                      display: false,
                      height: 1.25,
                    ).copyWith(color: muted),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class GuidedEmptyStateProgressItem {
  const GuidedEmptyStateProgressItem({
    required this.label,
    required this.count,
    required this.target,
  });

  final String label;
  final int count;
  final int target;
}

class _GuidedEmptyStateProgress extends StatelessWidget {
  const _GuidedEmptyStateProgress({
    required this.item,
    required this.isLoading,
  });

  final GuidedEmptyStateProgressItem item;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    final scheme = context.appColorScheme;
    final currentCount = item.count < 0 ? 0 : item.count;
    final target = item.target <= 0 ? 1 : item.target;
    final progress = (currentCount / target).clamp(0.0, 1.0).toDouble();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                item.label,
                style: AppTextStyles.resolve(
                  AppTextRole.caption,
                  display: false,
                ).copyWith(color: scheme.textSecondary),
              ),
            ),
            if (isLoading)
              Semantics(
                label: 'Loading ${item.label.toLowerCase()}',
                child: ExcludeSemantics(
                  child: Container(
                    width: 30.w,
                    height: 10.w,
                    decoration: BoxDecoration(
                      color: scheme.borderSubtle,
                      borderRadius: BorderRadius.circular(100),
                    ),
                  ),
                ),
              )
            else
              Text(
                '$currentCount/$target',
                style: AppTextStyles.resolve(
                  AppTextRole.caption,
                  display: false,
                  weight: AppTextWeight.bold,
                ).copyWith(color: scheme.textPrimary),
              ),
          ],
        ),
        Gap.h5,
        ClipRRect(
          borderRadius: BorderRadius.circular(100),
          child: isLoading
              ? Container(height: 5.w, color: scheme.borderSubtle)
              : LinearProgressIndicator(
                  value: progress,
                  minHeight: 5.w,
                  backgroundColor: scheme.borderSubtle,
                  color: scheme.textPrimary,
                ),
        ),
      ],
    );
  }
}
