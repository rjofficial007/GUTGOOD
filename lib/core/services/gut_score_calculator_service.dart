import 'package:gutgood/core/models/insights/ai_insight_details.dart';
import 'package:gutgood/core/models/insights/gut_score_record.dart';
import 'package:gutgood/core/models/journal/food_event_linking.dart';
import 'package:gutgood/core/models/journal/meal_log.dart';
import 'package:gutgood/core/models/journal/symptom_log.dart';
import 'package:gutgood/core/models/scans/scan_result.dart';

/// Pure deterministic service to calculate weekly GutGood scores from
/// confirmed food scans that have a score, including estimated scores.
class GutScoreCalculatorService {
  const GutScoreCalculatorService();

  /// Local calendar day key (YYYY-M-D) so bucketing matches what the user sees.
  static String dayKey(DateTime dt) {
    final local = dt.toLocal();
    return '${local.year}-${local.month}-${local.day}';
  }

  /// Local midnight for [dt]'s calendar day.
  static DateTime startOfLocalDay(DateTime dt) {
    final local = dt.toLocal();
    return DateTime(local.year, local.month, local.day);
  }

  static DateTime startOfLocalWeek(DateTime dt) {
    final local = dt.toLocal();
    return DateTime(local.year, local.month, local.day - local.weekday % 7);
  }

  static String _weeklyRecordId(DateTime weekStart) {
    final weekEnd = DateTime(
      weekStart.year,
      weekStart.month,
      weekStart.day + 6,
    );
    final weekYear = weekEnd.year;
    final firstWeekStart = startOfLocalWeek(DateTime(weekYear));
    final weekStartDay = DateTime.utc(
      weekStart.year,
      weekStart.month,
      weekStart.day,
    );
    final firstWeekStartDay = DateTime.utc(
      firstWeekStart.year,
      firstWeekStart.month,
      firstWeekStart.day,
    );
    final weekNumber =
        weekStartDay.difference(firstWeekStartDay).inDays ~/ 7 + 1;
    return 'weekly_${weekYear}_W${weekNumber.toString().padLeft(2, '0')}';
  }

  /// One Sunday–Saturday definition for every score writer and display.
  GutScoreRecord calculateWeeklyRecord({
    required String uid,
    required List<ScanResult> scans,
    required List<SymptomLog> symptoms,
    required List<MealLog> meals,
    required DateTime asOf,
    DateTime? recordedThrough,
  }) {
    final start = startOfLocalWeek(asOf);
    final continuityEnd = startOfLocalDay(asOf);
    final continuityStart = DateTime(
      continuityEnd.year,
      continuityEnd.month,
      continuityEnd.day - 27,
    );
    final logCutoff = recordedThrough ?? asOf;
    bool inWindow(DateTime time) =>
        !time.isBefore(start) && !time.isAfter(asOf);
    final weekScans = confirmedFoodScans(
      meals: meals,
      scans: scans,
    ).where((scan) => inWindow(scan.createdAt)).toList();
    final weekMeals = confirmedFoodMeals(meals: meals, scans: scans)
        .where(
          (meal) =>
              !meal.createdAt.isAfter(logCutoff) && inWindow(meal.eventTime),
        )
        .toList();
    final weekSymptoms = symptoms
        .where(
          (symptom) =>
              !symptom.createdAt.isAfter(logCutoff) &&
              inWindow(symptom.eventTime),
        )
        .toList();
    bool inContinuityWindow(DateTime time) =>
        !time.isBefore(continuityStart) && !time.isAfter(asOf);
    final continuityScans = confirmedFoodScans(
      meals: meals,
      scans: scans,
    ).where((scan) => inContinuityWindow(scan.createdAt)).toList();
    final continuityMeals = confirmedFoodMeals(meals: meals, scans: scans)
        .where(
          (meal) =>
              !meal.createdAt.isAfter(logCutoff) &&
              inContinuityWindow(meal.eventTime),
        )
        .toList();
    final continuitySymptoms = symptoms
        .where(
          (symptom) =>
              !symptom.createdAt.isAfter(logCutoff) &&
              inContinuityWindow(symptom.eventTime),
        )
        .toList();
    final scoredIndices =
        weekScans
            .where((scan) => scan.scoreAvailable)
            .map((scan) => scan.createdAt.toLocal().weekday % 7)
            .toSet()
            .toList()
          ..sort();
    return GutScoreRecord(
      id: _weeklyRecordId(start),
      uid: uid,
      type: 'weekly',
      scansCount: weekScans.length,
      mealsCount: weekMeals.length,
      symptomsCount: weekSymptoms.length,
      dailyScores: calculateWeeklyTrend(
        scans: weekScans,
        meals: weekMeals,
        endDate: asOf,
        recordedThrough: logCutoff,
      ),
      scoredDayIndices: scoredIndices,
      continuityDailyScores: calculateContinuityTrend(
        scans: continuityScans,
        meals: continuityMeals,
        startDate: continuityStart,
        endDate: asOf,
      ),
      continuityScoredDayIndices: [
        for (var i = 0; i < 28; i++)
          if (continuityScans.any((scan) {
            final scanDay = startOfLocalDay(scan.createdAt);
            final targetDay = DateTime(
              continuityStart.year,
              continuityStart.month,
              continuityStart.day + i,
            );
            return scan.scoreAvailable && scanDay == targetDay;
          }))
            i,
      ],
      continuityScansCount: continuityScans.length,
      continuityMealsCount: continuityMeals.length,
      continuitySymptomsCount: continuitySymptoms.length,
      continuityPeriodFrom: continuityStart.toUtc(),
      continuityPeriodTo: asOf.toUtc(),
      periodFrom: start.toUtc(),
      periodTo: DateTime(
        start.year,
        start.month,
        start.day + 7,
      ).subtract(const Duration(microseconds: 1)).toUtc(),
      createdAt: logCutoff.toUtc(),
    );
  }

  /// Calculates a score from confirmed food scans with an available rating.
  /// Estimated ratings are included; unavailable ratings are not.
  ///
  /// [meals] is used only to establish whether a scan was consumed.
  /// When there are no confirmed scans with an available score, the result is
  /// **0** — never a fabricated baseline.
  int calculateGutScore({
    required List<ScanResult> scans,
    required List<MealLog> meals,
  }) {
    final consumedScans = confirmedFoodScans(meals: meals, scans: scans);
    final scoredScans = consumedScans.where((scan) => scan.scoreAvailable).toList();
    if (scoredScans.isEmpty) return 0;

    return calculateAvgScanScore(scoredScans);
  }

  /// Calculates the average available score from scanned food products (0-100).
  ///
  /// Returns 0 when there are no scans — never invent a neutral baseline.
  /// Empty days in [calculateWeeklyTrend] must stay 0 in `dailyScores`.
  int calculateAvgScanScore(List<ScanResult> scans) {
    final scored = scans.where((scan) => scan.scoreAvailable).toList();
    if (scored.isEmpty) return 0;
    final sum = scored.fold<int>(
      0,
      (acc, scan) => acc + scan.score.clamp(0, 100),
    );
    return (sum / scored.length).round().clamp(0, 100);
  }

  /// Mean of measured days only. Explicit activity includes genuine zeros;
  /// legacy series without activity infer measured days from positive values.
  int averageOfScoredDays(
    List<int> dailyScores, {
    List<int>? scoredDayIndices,
  }) {
    final scored = scoredDayIndices == null
        ? dailyScores.where((s) => s > 0).toList()
        : [for (final index in scoredDayIndices) dailyScores[index]];
    if (scored.isEmpty) return 0;
    final sum = scored.fold<int>(0, (a, b) => a + b);
    return (sum / scored.length).round().clamp(0, 100);
  }

  /// Generates 7 daily score trends for the weekly recap chart / `dailyScores`.
  ///
  /// Days with no scored scan data get **0** — we do not invent a baseline.
  ///
  /// Day windows use the **local** calendar of [endDate] so charts line up with
  /// weekday labels on device. Confirmed meals place linked scans on the meal's
  /// occurrence day.
  List<int> calculateWeeklyTrend({
    required List<ScanResult> scans,
    required List<MealLog> meals,
    required DateTime endDate,
    DateTime? recordedThrough,
  }) {
    final scores = <int>[];
    final sunday = startOfLocalWeek(endDate);
    final consumedScans = confirmedFoodScans(meals: meals, scans: scans);
    final consumedMeals = confirmedFoodMeals(meals: meals, scans: scans);

    for (var i = 0; i < 7; i++) {
      final dayStart = DateTime(sunday.year, sunday.month, sunday.day + i);
      final dayEnd = DateTime(sunday.year, sunday.month, sunday.day + i + 1);

      final dayScans = consumedScans.where((s) {
        final t = s.createdAt.toLocal();
        return s.isLoggableProduct &&
            s.scoreAvailable &&
            !t.isAfter(endDate) &&
            !t.isBefore(dayStart) &&
            t.isBefore(dayEnd);
      }).toList();
      final dayMeals = consumedMeals.where((m) {
        final t = m.eventTime.toLocal();
        return !m.createdAt.isAfter(recordedThrough ?? endDate) &&
            !t.isAfter(endDate) &&
            !t.isBefore(dayStart) &&
            t.isBefore(dayEnd);
      }).toList();

      // No scan activity that day → no score available → 0 (do not fabricate).
      if (dayScans.isEmpty) {
        scores.add(0);
        continue;
      }

      final score = calculateGutScore(
        scans: dayScans,
        meals: dayMeals,
      );
      scores.add(score);
    }
    return scores;
  }

  /// Calculates 28 daily scores in chronological order for the ongoing score.
  /// It uses the same confirmed scan ratings and daily averaging as weekly
  /// trends; unscored days remain zero and are excluded from the mean.
  List<int> calculateContinuityTrend({
    required List<ScanResult> scans,
    required List<MealLog> meals,
    required DateTime startDate,
    required DateTime endDate,
  }) {
    final scores = <int>[];
    final start = startOfLocalDay(startDate);
    final consumedScans = confirmedFoodScans(meals: meals, scans: scans);

    for (var i = 0; i < 28; i++) {
      final dayStart = DateTime(start.year, start.month, start.day + i);
      final dayEnd = DateTime(start.year, start.month, start.day + i + 1);
      final dayScans = consumedScans.where((scan) {
        final time = scan.createdAt.toLocal();
        return scan.isLoggableProduct &&
            scan.scoreAvailable &&
            !time.isAfter(endDate) &&
            !time.isBefore(dayStart) &&
            time.isBefore(dayEnd);
      }).toList();
      scores.add(
        dayScans.isEmpty
            ? 0
            : calculateAvgScanScore(dayScans),
      );
    }
    return scores;
  }

  static String _formatDateRange(DateTime from, DateTime to) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final start = from.toLocal();
    final end = to.toLocal();
    if (start.year == end.year && start.month == end.month) {
      return '${months[start.month - 1]} ${start.day}–${end.day}';
    }
    return '${months[start.month - 1]} ${start.day}–${months[end.month - 1]} ${end.day}';
  }

  /// Deterministically generates the complete WeeklyRecap data structure.
  ///
  /// The headline averages measured daily scores; missing days do not produce
  /// a baseline and genuine zero scores remain part of the average.
  WeeklyRecap calculateWeeklyRecap({
    required List<ScanResult> recentScans,
    required List<SymptomLog> recentSymptoms,
    required List<MealLog> recentMeals,
    required List<int> weeklyTrend,
    List<int>? scoredDayIndices,
    DateTime? periodFrom,
    DateTime? periodTo,
  }) {
    // Count confirmed food events once. Scan-only records are eligible only
    // when their explicit consumption status is true.
    final totalLogs = uniqueFoodEventCount(
      meals: recentMeals,
      scans: recentScans,
    );
    final totalSymptoms = recentSymptoms.length;

    // Best day = highest real score only. 0 means "no score that day".
    final scoredIndices =
        scoredDayIndices ??
        [
          for (var i = 0; i < weeklyTrend.length; i++)
            if (weeklyTrend[i] > 0) i,
        ];
    var highestScore = -1;
    var bestDayIndex = -1;
    for (final i in scoredIndices) {
      if (weeklyTrend[i] > highestScore) {
        highestScore = weeklyTrend[i];
        bestDayIndex = i;
      }
    }

    const dayNames = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];
    var bestDayName = '';
    if (bestDayIndex != -1 && bestDayIndex < dayNames.length) {
      bestDayName = dayNames[bestDayIndex];
    }

    final trendAvg = averageOfScoredDays(
      weeklyTrend,
      scoredDayIndices: scoredIndices,
    );
    final displayAvg = scoredIndices.isNotEmpty ? trendAvg : 0;

    final scoredDays = scoredIndices.length;
    final scoreSub = scoredDays == 0
        ? 'No scored days yet'
        : '$scoredDays of 7 days scored';

    final foodLabel = totalLogs == 1 ? 'food' : 'foods';
    final symptomLabel = totalSymptoms == 1 ? 'symptom' : 'symptoms';
    final standaloneScans = standaloneScanRecords(
      meals: recentMeals,
      scans: recentScans,
    );
    final loggedLabel = totalLogs == 0
        ? 'foods'
        : recentMeals.isNotEmpty && standaloneScans.isNotEmpty
        ? 'meals and scans'
        : standaloneScans.isNotEmpty
        ? (standaloneScans.length == 1 ? 'scan' : 'scans')
        : recentMeals.length == 1
        ? 'meal'
        : 'meals';
    var summary =
        'You logged $totalLogs $foodLabel and $totalSymptoms $symptomLabel this week.';
    if (highestScore > 80) {
      summary += ' Great job maintaining a high gut score!';
    } else if (highestScore > 0) {
      summary +=
          ' Keep logging to discover more patterns and improve your score.';
    } else {
      summary += ' Log more foods to see your score!';
    }

    final resolvedPeriodFrom = periodFrom?.toLocal();
    final resolvedPeriodTo = periodTo?.toLocal();
    final dateRange = resolvedPeriodFrom != null && resolvedPeriodTo != null
        ? _formatDateRange(resolvedPeriodFrom, resolvedPeriodTo)
        : 'This Week';

    return WeeklyRecap(
      dateRange: dateRange,
      avgScore: displayAvg,
      gutScoreTrend: weeklyTrend,
      scoredDayIndices: scoredIndices,
      summary: summary,
      scoreSub: scoreSub,
      bestDay: bestDayName.isNotEmpty ? bestDayName : null,
      foodsLogged: totalLogs,
      loggedSub: loggedLabel,
      periodFrom: resolvedPeriodFrom,
      periodTo: resolvedPeriodTo,
      highlights: [
        if (totalLogs > 5)
          const RecapHighlight(
            icon: 'sparkles',
            text: 'Great logging consistency!',
            color: 'green',
          ),
        if (totalSymptoms > 0)
          const RecapHighlight(
            icon: 'alertCircle',
            text: 'Symptom logged. Keep tracking to find triggers.',
            color: 'purple',
          ),
      ],
    );
  }
}
