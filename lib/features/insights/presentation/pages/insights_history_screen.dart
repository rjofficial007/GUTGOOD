import 'dart:async';

import 'package:flutter/cupertino.dart' as cupertino;
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:gutgood/core/constants/app_icons.dart';
import 'package:gutgood/core/constants/app_sizes.dart';
import 'package:gutgood/core/di/di_instance.dart';
import 'package:gutgood/core/models/insights/ai_insight.dart';
import 'package:gutgood/core/models/insights/ai_insight_details.dart';
import 'package:gutgood/core/models/navigation/route_arguments.dart';
import 'package:gutgood/core/router/app_routes.dart';
import 'package:gutgood/core/theme/app_color_scheme.dart';
import 'package:gutgood/core/theme/app_text_styles.dart';
import 'package:gutgood/core/theme/app_visual_style.dart';
import 'package:gutgood/core/theme/insight_theme.dart';
import 'package:gutgood/core/utils/date_formatter.dart';
import 'package:gutgood/core/widgets/guided_empty_state.dart';
import 'package:gutgood/core/widgets/gut_app_bar.dart';
import 'package:gutgood/features/insights/presentation/providers/insights_notifier.dart';
import 'package:gutgood/infrastructure/firebase/firestore/insight_firestore_service.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

/// simple & clean insight history screen matching notification history style.
class InsightsHistoryScreen extends StatefulWidget {
  const InsightsHistoryScreen({super.key});

  @override
  State<InsightsHistoryScreen> createState() => _InsightsHistoryScreenState();
}

class _InsightsHistoryScreenState extends State<InsightsHistoryScreen> {
  late Future<List<AIInsight>> _future = _fetch();

  Future<List<AIInsight>> _fetch() => sl<InsightFirestoreService>().getInsightsHistory();

  Future<void> _reload() async {
    setState(() => _future = _fetch());
    try {
      await _future;
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: context.appColorScheme.cardBackground,
    body: FutureBuilder<List<AIInsight>>(
      future: _future,
      builder: (context, snapshot) {
        final history = snapshot.data ?? _getHistoryFromNotifier(context);
        final sortedHistory = [...history]..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));

        final isCupertino = AppVisualStyle.useCupertinoLook;
        final scrollView = CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
          slivers: [
            const GutSliverAppBar(title: 'Insight history', centerTitle: true, showBrandingIcon: false),
            if (isCupertino) cupertino.CupertinoSliverRefreshControl(onRefresh: _reload),

            if (sortedHistory.isEmpty && snapshot.connectionState == ConnectionState.waiting)
              SliverPadding(
                padding: EdgeInsets.symmetric(horizontal: AppSizes.p20, vertical: AppSizes.p16),
                sliver: const SliverToBoxAdapter(child: _InsightHistoryLoadingState()),
              )
            else if (sortedHistory.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: GuidedEmptyState(
                  headline: snapshot.hasError ? 'Couldn’t load insights' : 'Your story starts here',
                  description: snapshot.hasError
                      ? 'Your saved insights are unavailable right now. Check your connection and try again.'
                      : 'Your saved insights will appear here as you log meals and symptoms.',
                  actionLabel: snapshot.hasError ? 'Try again' : 'Back to insights',
                  onAction: snapshot.hasError ? _reload : () => context.pop(),
                  footerTitle: snapshot.hasError ? null : 'Your progress, saved',
                  footerDescription: snapshot.hasError ? null : 'Return here anytime to revisit the patterns your logs uncover.',
                  footerIcon: AppIcons.history,
                  padding: EdgeInsets.fromLTRB(AppSizes.p20, 0, AppSizes.p20, AppSizes.p24),
                  fillAvailableHeight: true,
                ),
              )
            else
              SliverPadding(
                padding: EdgeInsets.symmetric(horizontal: AppSizes.p20, vertical: AppSizes.p16),
                sliver: SliverList(delegate: SliverChildListDelegate([for (final insight in sortedHistory) _InsightHistoryTile(insight: insight)])),
              ),
          ],
        );

        if (isCupertino) return scrollView;

        return RefreshIndicator(onRefresh: _reload, color: context.appColorScheme.textPrimary, backgroundColor: context.appColorScheme.elevatedSurface, child: scrollView);
      },
    ),
  );

  static List<AIInsight> _getHistoryFromNotifier(BuildContext context) {
    try {
      return context.read<InsightsNotifier>().insightHistory;
    } on ProviderNotFoundException {
      return const [];
    }
  }
}

class _InsightHistoryLoadingState extends StatelessWidget {
  const _InsightHistoryLoadingState();

  @override
  Widget build(BuildContext context) {
    final scheme = context.appColorScheme;
    final placeholder = scheme.borderSubtle;

    return Semantics(
      label: 'Loading insight history',
      liveRegion: true,
      child: ExcludeSemantics(
        child: Column(
          children: [
            for (var index = 0; index < 3; index++) ...[
              Container(
                margin: EdgeInsets.only(bottom: AppSizes.p12),
                padding: EdgeInsets.all(AppSizes.p12),
                decoration: BoxDecoration(
                  color: scheme.elevatedSurface,
                  borderRadius: BorderRadius.circular(AppSizes.r20),
                  border: Border.all(color: scheme.borderSubtle),
                ),
                child: Row(
                  children: [
                    Container(
                      width: AppSizes.w52,
                      height: AppSizes.w52,
                      decoration: BoxDecoration(color: placeholder, borderRadius: BorderRadius.circular(AppSizes.r12)),
                    ),
                    Gap.w16,
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _HistorySkeletonBar(width: 142, color: placeholder),
                          Gap.h8,
                          _HistorySkeletonBar(width: double.infinity, height: 11, color: placeholder),
                        ],
                      ),
                    ),
                    Gap.w12,
                    Container(
                      width: AppSizes.w52,
                      height: AppSizes.w52,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: placeholder, width: 4),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _HistorySkeletonBar extends StatelessWidget {
  const _HistorySkeletonBar({required this.width, required this.color, this.height = 14});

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

class _InsightHistoryTile extends StatelessWidget {
  const _InsightHistoryTile({required this.insight});

  final AIInsight insight;

  @override
  Widget build(BuildContext context) {
    final title = insight.topInsight?.title.isNotEmpty == true ? insight.topInsight!.title : (insight.healingGoal?.isNotEmpty == true ? insight.healingGoal! : 'Gut Score Analysis');

    final dateFormatted = DateFormatter.formatDate(insight.updatedAt);
    final timeFormatted = DateFormat('h:mm a').format(insight.updatedAt);
    final subtitle = '$dateFormatted • $timeFormatted';
    final score = insight.gutScore.clamp(0, 100).toInt();
    final scoreLabel = insight.hasGutScore ? 'Gut score $score out of 100' : 'Gut score unavailable';
    final semanticLabel = '$title, $subtitle, $scoreLabel';

    final scoreColor = context.insightColor(score >= 70 ? const Color(0xFF15803D) : (score >= 50 ? const Color(0xFFB45309) : const Color(0xFFDC2626)));
    final trackColor = context.insightColor(score >= 70 ? const Color(0xFFDCFCE7) : (score >= 50 ? const Color(0xFFFEF3C7) : const Color(0xFFFEE2E2)));

    void openInsightDetails() {
      final summary = insight.topInsight;
      if (summary != null &&
          (summary.title.trim().isNotEmpty || summary.description.trim().isNotEmpty || summary.observation?.trim().isNotEmpty == true)) {
        context.push(AppRoutes.insightDetails, extra: summary);
        return;
      }

      final pattern = insight.detectedPatterns.firstOrNull;
      if (pattern != null) {
        final trigger = pattern.trigger.trim();
        final reaction = pattern.reaction.trim();
        final title = reaction.isNotEmpty && trigger.isNotEmpty
            ? '$reaction after $trigger'
            : (reaction.isNotEmpty ? reaction : (trigger.isNotEmpty ? '$trigger observation' : 'Your food and symptom observation'));
        final description = pattern.description.trim().isNotEmpty
            ? pattern.description
            : 'This observation is based on your logged meals and symptoms.';
        context.push(
          AppRoutes.insightDetails,
          extra: InsightSummary(
            id: pattern.id,
            title: title,
            description: description,
            type: 'Pattern',
            domain: pattern.type,
            observation: reaction.isNotEmpty ? reaction : null,
            involvedFoods: pattern.involvedFoods,
            strength: pattern.confidence,
            confidenceScore: pattern.confidenceScore,
            frequency: pattern.frequency > 0 ? pattern.frequency : null,
            evidenceRatio: pattern.evidenceRatio,
            positiveCount: pattern.positiveCount,
            negativeCount: pattern.negativeCount,
          ),
        );
        return;
      }

      final highlight = insight.validTopTrigger ?? insight.topTrigger ?? insight.topHealing;
      if (highlight != null) {
        final isTrigger = insight.validTopTrigger != null || insight.topTrigger != null;
        context.push(
          AppRoutes.highlightDetail,
          extra: HighlightDetailArgs(
            tag: isTrigger ? 'Something to watch' : 'What’s improving',
            emoji: highlight.emoji,
            imageUrl: highlight.imageUrl,
            userImageUrl: highlight.userImageUrl,
            title: highlight.food,
            body: highlight.effects,
            accentColor: isTrigger ? 0xFFF08019 : 0xFF14A38F,
            backgroundColor: isTrigger ? 0xFFFDF1E7 : 0xFFE9F6F3,
            chartType: isTrigger ? 'trigger' : 'healing',
            footLeft: highlight.timeframe,
            frequency: highlight.frequency,
            whyPoints: highlight.whyPoints,
          ),
        );
        return;
      }

      context.push(AppRoutes.scoreBreakdown, extra: insight);
    }

    return Semantics(
      button: true,
      label: semanticLabel,
      onTap: openInsightDetails,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: openInsightDetails,
        child: Container(
          margin: EdgeInsets.only(bottom: AppSizes.p12),
          padding: EdgeInsets.all(AppSizes.p12),
          decoration: BoxDecoration(
            color: context.appColorScheme.elevatedSurface,
            borderRadius: BorderRadius.circular(AppSizes.r20),
            border: Border.all(color: context.appColorScheme.borderSubtle),
          ),
          child: Row(
            children: [
              // 1. Left History Icon Container (52x52)
              Container(
                width: AppSizes.w52,
                height: AppSizes.w52,
                decoration: BoxDecoration(color: context.appColorScheme.border.withAlpha(51), borderRadius: BorderRadius.circular(AppSizes.r12)),
                alignment: Alignment.center,
                child: Icon(AppIcons.history, color: context.appColorScheme.textPrimary, size: AppSizes.icon24),
              ),
              Gap.w16,

              // 2. Info (Title & Date + Time Subtitle)
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      softWrap: true,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.resolve(
                        AppTextRole.bodySmall,
                        weight: AppTextWeight.semibold,
                      ).copyWith(color: context.appColorScheme.textPrimary),
                    ),
                    Gap.h2,
                    Text(
                      subtitle,
                      softWrap: true,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.resolve(
                        AppTextRole.caption,
                        weight: AppTextWeight.regular,
                      ).copyWith(color: context.appColorScheme.textMuted),
                    ),
                  ],
                ),
              ),
              Gap.w12,

              // 3. Score Badge (Circular Progress Ring)
              SizedBox(
                width: AppSizes.w52,
                height: AppSizes.w52,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    CircularProgressIndicator(
                      value: insight.hasGutScore ? (score / 100.0).clamp(0.0, 1.0) : 0,
                      strokeWidth: 4,
                      strokeCap: StrokeCap.round,
                      backgroundColor: trackColor,
                      valueColor: AlwaysStoppedAnimation<Color>(scoreColor),
                    ),
                    Text(insight.hasGutScore ? '$score' : '0', style: context.labelBold),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
