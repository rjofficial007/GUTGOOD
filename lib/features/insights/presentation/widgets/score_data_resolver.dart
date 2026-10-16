import 'package:flutter/widgets.dart';
import 'package:gutgood/core/models/models.dart';
import 'package:gutgood/features/insights/presentation/providers/insights_notifier.dart';
import 'package:gutgood/features/profile/presentation/providers/profile_provider.dart';
import 'package:provider/provider.dart';

/// Resolves the current score from profile state, Insights state, or a snapshot.
abstract final class ScoreDataResolver {
  static GutScoreRecord? resolveRecord(BuildContext context) {
    try {
      final record = context.watch<ProfileNotifier>().latestScoreRecord;
      if (record != null) return record;
    } on ProviderNotFoundException {
      // Standalone and history widgets can be hosted without ProfileNotifier.
    }
    try {
      return context.watch<InsightsNotifier>().latestScoreRecord;
    } on ProviderNotFoundException {
      return null;
    }
  }

  static int resolveScore(BuildContext context, AIInsight insight) {
    try {
      return context.watch<ProfileNotifier>().gutScore.clamp(0, 100).toInt();
    } on ProviderNotFoundException {
      // Fall back to the most recent score record or this insight snapshot.
    }
    final record = resolveRecord(context);
    if (record != null) return record.gutScore.clamp(0, 100).toInt();
    return insight.gutScore.clamp(0, 100).toInt();
  }

  static bool hasScore(BuildContext context, AIInsight insight) {
    try {
      return context.watch<ProfileNotifier>().hasGutScore;
    } on ProviderNotFoundException {
      // Fall back to the record or snapshot when profile state is unavailable.
    }
    return resolveRecord(context)?.hasScore ?? insight.hasGutScore;
  }
}
