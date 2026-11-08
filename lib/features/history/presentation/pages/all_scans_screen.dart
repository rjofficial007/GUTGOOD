import 'dart:async';

import 'package:flutter/cupertino.dart' as cupertino;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:gutgood/core/constants/app_icons.dart';
import 'package:gutgood/core/constants/app_sizes.dart';
import 'package:gutgood/core/constants/app_strings.dart';
import 'package:gutgood/core/models/models.dart';
import 'package:gutgood/core/theme/app_color_scheme.dart';
import 'package:gutgood/core/theme/app_visual_style.dart';
import 'package:gutgood/core/widgets/widgets.dart';
import 'package:gutgood/features/history/presentation/providers/history_notifier.dart';
import 'package:gutgood/features/history/presentation/widgets/history_section.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

class AllScansScreen extends StatefulWidget {
  const AllScansScreen({super.key});

  @override
  State<AllScansScreen> createState() => _AllScansScreenState();
}

class _AllScansScreenState extends State<AllScansScreen> {
  final ScrollController _scrollController = ScrollController();
  static final DateFormat _fullDateFormat = DateFormat('MMMM d, yyyy');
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
      unawaited(context.read<HistoryNotifier>().loadMoreScans());
    }
  }

  void _scheduleViewportFillCheck(HistoryNotifier notifier) {
    if (_viewportCheckScheduled || notifier.scansLoading || notifier.scansLoadingMore || !notifier.scansHasMore) {
      return;
    }
    _viewportCheckScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _viewportCheckScheduled = false;
      if (!mounted || !_scrollController.hasClients) return;
      final position = _scrollController.position;
      if (position.hasContentDimensions && position.maxScrollExtent <= 0) {
        unawaited(notifier.loadMoreScans());
      }
    });
  }

  Map<String, List<HistoricalScan>> _groupHistoryByDate(List<ScanResult> scans) {
    final grouped = <String, List<HistoricalScan>>{};
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));

    for (final scan in scans) {
      final item = HistoricalScan(data: scan, createdAt: scan.createdAt, userImageUrl: scan.userImageUrl);
      final date = item.createdAt;
      final scanDay = DateTime(date.year, date.month, date.day);

      final String key;
      if (scanDay == today) {
        key = AppStrings.today;
      } else if (scanDay == yesterday) {
        key = AppStrings.yesterday;
      } else {
        key = _fullDateFormat.format(date);
      }
      grouped.putIfAbsent(key, () => []).add(item);
    }
    return grouped;
  }

  @override
  Widget build(BuildContext context) {
    final notifier = context.watch<HistoryNotifier>();
    final isCupertino = AppVisualStyle.useCupertinoLook;
    final allScans = notifier.visibleScans;

    _scheduleViewportFillCheck(notifier);

    final scrollView = CustomScrollView(
      scrollCacheExtent: const ScrollCacheExtent.pixels(600), controller: _scrollController,
      physics: isCupertino ? const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()) : const AlwaysScrollableScrollPhysics(),
      slivers: [
        const GutSliverAppBar(title: AppStrings.aiScanHistory, showBrandingIcon: false),
        if (isCupertino) cupertino.CupertinoSliverRefreshControl(onRefresh: notifier.refreshAll),
        if (notifier.scansLoading && allScans.isEmpty) const _Loading() else if (allScans.isEmpty) const _Empty() else _List(groupedHistory: _groupHistoryByDate(allScans)),
        if (notifier.scansLoadingMore)
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
            ),
          ),
      ],
    );

    return Scaffold(
      backgroundColor: context.appColorScheme.cardBackground,
      body: isCupertino ? scrollView : RefreshIndicator(onRefresh: notifier.refreshAll, color: context.appColorScheme.textPrimary, child: scrollView),
    );
  }
}

class _Loading extends StatelessWidget {
  const _Loading();

  @override
  Widget build(BuildContext context) => SliverPadding(
    padding: EdgeInsets.symmetric(horizontal: AppSizes.p20, vertical: AppSizes.p16),
    sliver: const SliverToBoxAdapter(child: ShimmerGridLoader(itemCount: 8, variant: ShimmerVariant.scanHistory)),
  );
}

class _Empty extends StatelessWidget {
  const _Empty();

  @override
  Widget build(BuildContext context) => const SliverFillRemaining(
    hasScrollBody: false,
    child: EmptyStateWidget(icon: AppIcons.scan, title: AppStrings.noScansYet, description: AppStrings.startScanningProducts),
  );
}

class _List extends StatelessWidget {
  const _List({required this.groupedHistory});
  final Map<String, List<HistoricalScan>> groupedHistory;

  @override
  Widget build(BuildContext context) {
    final dateKeys = groupedHistory.keys.toList(growable: false);

    return SliverPadding(
      padding: EdgeInsets.symmetric(horizontal: AppSizes.p20, vertical: AppSizes.p16),
      sliver: SliverList(
        delegate: SliverChildBuilderDelegate(
          (context, index) {
            final dateKey = dateKeys[index];
            final items = groupedHistory[dateKey]!;
            return KeyedSubtree(
              key: ValueKey<String>(dateKey),
              child: HistorySection(title: dateKey, items: items),
            );
          },
          childCount: dateKeys.length,
          findChildIndexCallback: (key) {
            if (key is! ValueKey<String>) return null;
            final idx = dateKeys.indexOf(key.value);
            return idx >= 0 ? idx : null;
          },
        ),
      ),
    );
  }
}
