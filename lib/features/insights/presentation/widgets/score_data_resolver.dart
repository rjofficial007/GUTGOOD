import 'package:flutter/widgets.dart';
import 'package:gutgood/core/models/models.dart';
import 'package:gutgood/features/insights/presentation/providers/insights_notifier.dart';
import 'package:gutgood/features/profile/presentation/providers/profile_provider.dart';
import 'package:provider/provider.dart';

enum GenzTone { lime, ink, blue, pink, lilac }

class GutScoreTagResult {
  const GutScoreTagResult({required this.text, required this.tone});

  /// The badge display text (e.g. '+4 vs yesterday', '-3 vs yesterday', 'starting baseline').
  final String text;

  /// Visual tone sticker styling.
  final GenzTone tone;
}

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
      final profile = context.watch<ProfileNotifier>();
      if (profile.hasGutScore) {
        return profile.gutScore.clamp(0, 100).toInt();
      }
    } on ProviderNotFoundException {
      // Fall back to the most recent score record or this insight snapshot.
    }
    final record = resolveRecord(context);
    if (record != null) return record.allTimeScore.clamp(0, 100).toInt();
    return insight.gutScore.clamp(0, 100).toInt();
  }

  static bool hasScore(BuildContext context, AIInsight insight) {
    try {
      if (context.watch<ProfileNotifier>().hasGutScore) return true;
    } on ProviderNotFoundException {
      // Fall back to the record or snapshot when profile state is unavailable.
    }
    return resolveRecord(context)?.hasAllTimeScore ?? insight.hasGutScore;
  }

  /// Resolves a contextual, user-friendly badge tag for the Gut Score Card.
  ///
  /// Examples:
  /// - `+4 vs yesterday` (when last scored day increased vs yesterday)
  /// - `-3 vs yesterday` (when last scored day decreased vs yesterday)
  /// - `same vs yesterday` (when last scored day remained equal to yesterday)
  /// - `+4 vs prev scored day` (when previous scored day was >1 day ago)
  /// - `starting baseline` for a user's first scored period
  /// - `new week` only for legacy weekly records without continuity data
  static GutScoreTagResult resolveTag({required bool hasScore, GutScoreRecord? scoreRecord, List<double> series = const [], int? delta, String? scoreDiff, bool hasPreviousWeekScore = false}) {
    if (!hasScore) {
      return const GutScoreTagResult(text: 'starting baseline', tone: GenzTone.lime);
    }

    if (scoreRecord?.hasAllTimeData == true && scoreRecord!.hasContinuityData) {
      if (scoreRecord.continuityScoredDayCount == 0) {
        return const GutScoreTagResult(text: 'no recent scores', tone: GenzTone.blue);
      }
      if (scoreRecord.continuityScoredDayCount == 1) {
        return const GutScoreTagResult(text: '1 recent day', tone: GenzTone.blue);
      }
    }

    var dailyScores = const <int>[];
    var scoredIndices = const <int>[];

    if (scoreRecord != null && scoreRecord.hasContinuityData) {
      dailyScores = scoreRecord.continuityDailyScores;
      scoredIndices = scoreRecord.continuityScoredIndices;
    } else if (scoreRecord != null && scoreRecord.dailyScores.isNotEmpty) {
      dailyScores = scoreRecord.dailyScores;
      scoredIndices = scoreRecord.scoredIndices;
    } else if (series.isNotEmpty) {
      dailyScores = [for (final v in series) v.round()];
      scoredIndices = [
        for (var i = 0; i < series.length; i++)
          if (series[i] > 0) i,
      ];
    }

    final scoredCount = scoredIndices.length;

    if (scoredCount <= 1) {
      if (delta != null && delta != 0) {
        final sign = delta > 0 ? '+' : '';
        return GutScoreTagResult(text: '$sign$delta vs yesterday', tone: delta > 0 ? GenzTone.lime : GenzTone.pink);
      }
      if (scoreDiff != null && scoreDiff.trim().isNotEmpty) {
        final raw = scoreDiff.trim();
        if (scoreRecord?.hasContinuityData != true && hasPreviousWeekScore && raw.toLowerCase().startsWith('starting baseline')) {
          return const GutScoreTagResult(text: 'new week', tone: GenzTone.blue);
        }
        final text = raw.contains('vs') ? raw : '$raw vs yesterday';
        final tone = raw.startsWith('-') ? GenzTone.pink : GenzTone.lime;
        return GutScoreTagResult(text: text, tone: tone);
      }
      return scoreRecord?.hasContinuityData != true && hasPreviousWeekScore
          ? const GutScoreTagResult(text: 'new week', tone: GenzTone.blue)
          : const GutScoreTagResult(text: 'starting baseline', tone: GenzTone.lime);
    }

    final lastIdx = scoredIndices.last;
    final prevIdx = scoredIndices[scoredCount - 2];
    final lastScore = dailyScores[lastIdx];
    final prevScore = dailyScores[prevIdx];
    final diff = lastScore - prevScore;

    final isYesterday = (lastIdx - prevIdx) == 1;
    final targetLabel = isYesterday ? 'yesterday' : 'prev scored day';

    if (diff > 0) {
      return GutScoreTagResult(text: '+$diff vs $targetLabel', tone: GenzTone.lime);
    } else if (diff < 0) {
      return GutScoreTagResult(text: '$diff vs $targetLabel', tone: GenzTone.pink);
    } else {
      return GutScoreTagResult(text: 'same vs $targetLabel', tone: GenzTone.blue);
    }
  }
}
