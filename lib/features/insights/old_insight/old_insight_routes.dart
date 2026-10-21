import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:genz_insights/genz_insights.dart';
import 'package:go_router/go_router.dart';
import 'package:gutgood/core/models/models.dart';
import 'package:gutgood/core/router/app_routes.dart';
import 'package:gutgood/features/insights/old_insight/presentation/pages/insight_detail_screen.dart';
import 'package:gutgood/features/insights/old_insight/presentation/pages/pattern_detail_screen.dart';
import 'package:gutgood/features/insights/old_insight/presentation/pages/smart_insight_detail_screen.dart';
import 'package:gutgood/features/insights/old_insight/presentation/pages/synergy_detail_screen.dart';
import 'package:gutgood/features/insights/old_insight/presentation/widgets/bento/insight_bento_screens.dart';
import 'package:gutgood/features/insights/presentation/providers/insights_notifier.dart';
import 'package:provider/provider.dart';

/// Route builders for archived Insights experiences.
///
/// These are intentionally not registered by the main app router. Add the desired
/// route groups back to their shell branches if an archived screen is reused.
abstract final class OldInsightRoutes {
  static List<GoRoute> get insightBranch => [
    GoRoute(
      path: AppRoutes.insightDetail,
      builder: (context, state) {
        final insight = state.extra is AIInsight ? state.extra as AIInsight : context.read<InsightsNotifier>().latestInsight;
        return InsightDetailScreen(
          insight:
              insight ??
              AIInsight(
                gutScore: 0,
                hasGutScore: false,
                updatedAt: DateTime.now(),
                status: AIInsight.statusInsufficientData,
                origin: AIInsight.originRuleBased,
                type: 'Rule-based',
                confidenceLevel: 'Building baseline',
              ),
        );
      },
    ),
    GoRoute(
      path: AppRoutes.patternDetail,
      builder: (context, state) {
        final pattern = state.extra is BodyPattern
            ? state.extra as BodyPattern
            : (context.read<InsightsNotifier>().prioritizedPatterns.firstOrNull ??
                  BodyPattern(type: 'Pattern', trigger: 'Meal', reaction: 'Symptom', frequency: 1, confidence: 'Medium', description: 'Pattern details', updatedAt: DateTime.now().toIso8601String()));
        return PatternDetailScreen(pattern: pattern);
      },
    ),
    GoRoute(
      path: AppRoutes.smartInsightDetail,
      builder: (context, state) {
        final insight = state.extra is InsightSummary
            ? state.extra as InsightSummary
            : state.extra is AIInsight
            ? ((state.extra as AIInsight).topInsight ?? const InsightSummary(title: 'Top Insight', description: 'Insight details', type: 'Pattern'))
            : (context.read<InsightsNotifier>().latestInsight?.topInsight ?? const InsightSummary(title: 'Top Insight', description: 'Insight details', type: 'Pattern'));
        return SmartInsightDetailScreen(insight: insight);
      },
    ),
    GoRoute(
      path: AppRoutes.fiberSynergyDetail,
      builder: (context, state) {
        if (state.extra is BodyPattern) return SynergyDetailScreen(pattern: state.extra as BodyPattern);
        return SynergyDetailScreen(insight: state.extra is AIInsight ? state.extra as AIInsight : null);
      },
    ),
    GoRoute(
      path: AppRoutes.foodIntelligence,
      builder: (context, state) => FoodIntelligenceScreen(insight: state.extra is AIInsight ? state.extra as AIInsight : null),
    ),
    GoRoute(
      path: AppRoutes.topFoods,
      builder: (context, state) => TopFoodsScreen(insight: state.extra is AIInsight ? state.extra as AIInsight : null),
    ),
  ];

  static List<GoRoute> get profileBranch => [
    GoRoute(
      path: AppRoutes.genzInsight,
      redirect: (context, state) => kDebugMode ? null : AppRoutes.insights,
      pageBuilder: (context, state) {
        final screen = InsightGenzScreen(
          onBack: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go(AppRoutes.profile);
            }
          },
          onOpenRoute: (path) => context.push(path),
        );
        if (defaultTargetPlatform == TargetPlatform.iOS) {
          return CupertinoPage<void>(key: state.pageKey, child: screen);
        }
        return MaterialPage<void>(key: state.pageKey, child: screen);
      },
    ),
  ];
}
