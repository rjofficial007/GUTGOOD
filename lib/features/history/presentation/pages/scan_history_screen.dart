import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:gutgood/core/constants/app_icons.dart';
import 'package:gutgood/core/constants/app_sizes.dart';
import 'package:gutgood/core/constants/app_strings.dart';
import 'package:gutgood/core/models/models.dart';
import 'package:gutgood/core/router/app_routes.dart';
import 'package:gutgood/core/theme/app_color_scheme.dart';
import 'package:gutgood/core/theme/app_text_styles.dart';
import 'package:gutgood/core/theme/app_visual_style.dart';
import 'package:gutgood/core/utils/responsive.dart';
import 'package:gutgood/core/widgets/guided_empty_state.dart';
import 'package:gutgood/core/widgets/gut_app_bar.dart';
import 'package:gutgood/features/history/presentation/providers/history_notifier.dart';
import 'package:gutgood/features/history/presentation/widgets/journal_timeline_widgets.dart';
import 'package:provider/provider.dart';

class ScanHistoryScreen extends StatefulWidget {
  const ScanHistoryScreen({super.key});

  @override
  State<ScanHistoryScreen> createState() => _ScanHistoryScreenState();
}

class _ScanHistoryScreenState extends State<ScanHistoryScreen> {
  final ScrollController _scrollController = ScrollController();
  bool _viewportCheckScheduled = false;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final position = _scrollController.position;
    if (position.hasContentDimensions && position.extentAfter < 350) {
      unawaited(context.read<HistoryNotifier>().loadMoreForCurrentFilter());
    }
  }

  /// Automatically fetches the next page if the current filter's items don't
  /// fill the viewport yet and more pages exist in Firestore.
  void _scheduleViewportFillCheck(HistoryNotifier notifier) {
    if (_viewportCheckScheduled || notifier.isLoading || notifier.isLoadingMore || !notifier.hasMoreForCurrentFilter) {
      return;
    }
    _viewportCheckScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _viewportCheckScheduled = false;
      if (!mounted || !_scrollController.hasClients) return;
      final position = _scrollController.position;
      if (position.hasContentDimensions && position.extentAfter < 200) {
        unawaited(notifier.loadMoreForCurrentFilter());
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final notifier = context.watch<HistoryNotifier>();
    final isCupertino = AppVisualStyle.useCupertinoLook;
    final entries = notifier.filteredEntries;

    _scheduleViewportFillCheck(notifier);

    final scrollView = CustomScrollView(
      controller: _scrollController,
      cacheExtent: 600,
      physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
      slivers: [
        const GutSliverAppBar(title: AppStrings.history),
        // Pinned Filter Bar (Stacked/Sticky at the top matching InsightsScreen)
        SliverPersistentHeader(
          pinned: true,
          delegate: _StickyJournalFilterDelegate(
            isCupertino: isCupertino,
            child: Container(
              color: context.appColorScheme.cardBackground,
              alignment: Alignment.centerLeft,
              child: JournalFilterBar(selectedFilter: notifier.currentFilter, onFilterChanged: notifier.setFilter),
            ),
          ),
        ),

        if (notifier.isLoading && entries.isEmpty) const _HistoryHubLoading() else if (entries.isEmpty) const _HistoryEmptyState() else _TimelineBody(entries: entries),

        if (notifier.isLoadingMore)
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
            ),
          ),

        SliverToBoxAdapter(child: Gap.h40),
      ],
    );

    return Scaffold(backgroundColor: context.appColorScheme.cardBackground, body: scrollView);
  }
}

class _StickyJournalFilterDelegate extends SliverPersistentHeaderDelegate {
  _StickyJournalFilterDelegate({required this.child, required this.isCupertino});
  final Widget child;
  final bool isCupertino;

  double get _extent => isCupertino ? 44 + 10.w : 44.w;

  @override
  double get minExtent => _extent;
  @override
  double get maxExtent => _extent;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) => child;

  @override
  bool shouldRebuild(_StickyJournalFilterDelegate oldDelegate) => oldDelegate.isCupertino != isCupertino || oldDelegate.child != child;
}

class _HistoryHubLoading extends StatelessWidget {
  const _HistoryHubLoading();

  @override
  Widget build(BuildContext context) {
    final scheme = context.appColorScheme;
    final placeholder = scheme.borderSubtle;

    return SliverPadding(
      padding: EdgeInsets.fromLTRB(16.w, 10.w, 16.w, 0),
      sliver: SliverToBoxAdapter(
        child: Semantics(
          label: 'Loading history',
          liveRegion: true,
          child: ExcludeSemantics(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var group = 0; group < 2; group++) ...[
                  Padding(
                    padding: EdgeInsets.only(left: AppSizes.p14, top: AppSizes.p10, bottom: AppSizes.p16),
                    child: _HistorySkeletonBar(width: group == 0 ? 86 : 70, height: 11, color: placeholder),
                  ),
                  for (var item = 0; item < 2; item++) _JournalTimelineSkeletonEntry(placeholder: placeholder, cardColor: scheme.cardBackground, borderColor: scheme.borderSubtle, isLast: item == 1),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _JournalTimelineSkeletonEntry extends StatelessWidget {
  const _JournalTimelineSkeletonEntry({required this.placeholder, required this.cardColor, required this.borderColor, required this.isLast});

  final Color placeholder;
  final Color cardColor;
  final Color borderColor;
  final bool isLast;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 96.w,
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          width: 60.w,
          child: Stack(
            alignment: Alignment.topCenter,
            children: [
              if (!isLast)
                Positioned(
                  top: 38.w,
                  bottom: 0,
                  child: Container(width: 2.w, color: borderColor),
                ),
              Column(
                children: [
                  Padding(
                    padding: EdgeInsets.only(top: 2.w),
                    child: _HistorySkeletonBar(width: 34.w, height: 9.w, color: placeholder),
                  ),
                  Gap.h14,
                  Container(
                    width: 30.w,
                    height: 30.w,
                    decoration: BoxDecoration(color: placeholder, shape: BoxShape.circle),
                  ),
                ],
              ),
            ],
          ),
        ),
        Expanded(
          child: Padding(
            padding: EdgeInsets.only(bottom: AppSizes.p16, right: AppSizes.p16),
            child: Container(
              padding: EdgeInsets.all(AppSizes.p4),
              decoration: BoxDecoration(
                color: cardColor,
                borderRadius: BorderRadius.circular(AppSizes.r20),
                border: Border.all(color: borderColor),
              ),
              child: Row(
                children: [
                  Container(
                    width: AppSizes.p64,
                    height: AppSizes.p64,
                    decoration: BoxDecoration(color: placeholder, borderRadius: BorderRadius.circular(AppSizes.r12)),
                  ),
                  Gap.w8,
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _HistorySkeletonBar(width: 120.w, height: 13.w, color: placeholder),
                        Gap.h8,
                        _HistorySkeletonBar(width: 72.w, height: 9.w, color: placeholder),
                      ],
                    ),
                  ),
                  Gap.w8,
                  Container(
                    width: AppSizes.p64,
                    height: AppSizes.p64,
                    decoration: BoxDecoration(
                      color: placeholder.withAlpha(45),
                      borderRadius: BorderRadius.circular(AppSizes.r12),
                      border: Border.all(color: placeholder),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

class _HistorySkeletonBar extends StatelessWidget {
  const _HistorySkeletonBar({required this.width, required this.height, required this.color});

  final double width;
  final double height;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    height: height,
    decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(AppSizes.r8)),
  );
}

class _HistoryEmptyState extends StatelessWidget {
  const _HistoryEmptyState();

  @override
  Widget build(BuildContext context) => SliverFillRemaining(
    hasScrollBody: false,
    child: GuidedEmptyState(
      headline: AppStrings.noEntriesFound,
      description: AppStrings.emptyHistoryDesc,
      footerTitle: 'Your history grows over time',
      footerDescription: 'New meals, product scans, and symptom logs will appear here as you record them.',
      footerIcon: AppIcons.history,
      padding: EdgeInsets.fromLTRB(16.w, 0, 16.w, 28.w),
      fillAvailableHeight: true,
    ),
  );
}

class _TimelineBody extends StatelessWidget {
  const _TimelineBody({required this.entries});
  final List<JournalEntry> entries;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));

    final groups = <String, List<JournalEntry>>{};
    for (final entry in entries) {
      final entryDate = DateTime(entry.createdAt.year, entry.createdAt.month, entry.createdAt.day);

      final String headerKey;
      if (entryDate == today) {
        headerKey = '${AppStrings.today} • ${_formatMonthDay(entry.createdAt)}';
      } else if (entryDate == yesterday) {
        headerKey = '${AppStrings.yesterday} • ${_formatMonthDay(entry.createdAt)}';
      } else {
        headerKey = _formatMonthDay(entry.createdAt, includeYear: entry.createdAt.year != now.year);
      }

      groups.putIfAbsent(headerKey, () => []).add(entry);
    }

    final groupKeys = groups.keys.toList(growable: false);

    return SliverList(
      delegate: SliverChildBuilderDelegate(
        (context, index) {
          final key = groupKeys[index];
          final groupEntries = groups[key]!;

          return KeyedSubtree(
            key: ValueKey<String>(key),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: EdgeInsets.only(left: AppSizes.p14, top: AppSizes.p10, bottom: AppSizes.p16),
                  child: Text(key, style: context.captionBold.copyWith(color: context.appColorScheme.textSecondary)),
                ),
                for (var i = 0; i < groupEntries.length; i++)
                  KeyedSubtree(
                    key: ValueKey<String>('${groupEntries[i].type.name}_${groupEntries[i].id}'),
                    child: JournalTimelineEntry(entry: groupEntries[i], isFirst: i == 0, isLast: i == groupEntries.length - 1, onTap: () => _handleEntryTap(context, groupEntries[i])),
                  ),
              ],
            ),
          );
        },
        childCount: groupKeys.length,
        findChildIndexCallback: (key) {
          if (key is! ValueKey<String>) return null;
          final idx = groupKeys.indexOf(key.value);
          return idx >= 0 ? idx : null;
        },
      ),
    );
  }

  String _formatMonthDay(DateTime date, {bool includeYear = false}) {
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    final base = '${months[date.month - 1]} ${date.day}';
    return includeYear ? '$base, ${date.year}' : base;
  }

  void _handleEntryTap(BuildContext context, JournalEntry entry) {
    if (entry.type == JournalEntryType.meal && entry.meal != null) {
      context.push(AppRoutes.mealDetail, extra: entry.meal);
    } else if (entry.type == JournalEntryType.scan && entry.scan != null) {
      context.push(
        AppRoutes.scanResult,
        extra: ScanResultArgs(scanData: entry.scan!, heroTag: entry.id),
      );
    } else if (entry.type == JournalEntryType.symptom && entry.symptom != null) {
      context.push(AppRoutes.symptomDetail, extra: entry.symptom);
    }
  }
}
