import 'package:equatable/equatable.dart';
import 'package:gutgood/core/utils/date_time_utils.dart';
import 'package:gutgood/core/utils/insight_values.dart';

/// Represents a deterministically calculated Gut Score record.
/// Stored in Firestore under `user_profiles/{uid}/gut_scores/{scoreId}`.
class GutScoreRecord extends Equatable {
  const GutScoreRecord({
    required this.id,
    required this.uid,
    required this.type,
    required this.scansCount,
    required this.mealsCount,
    required this.symptomsCount,
    this.dailyScores = const [],
    this.scoredDayIndices,
    this.continuityDailyScores = const [],
    this.continuityScoredDayIndices,
    this.continuityScansCount,
    this.continuityMealsCount,
    this.continuitySymptomsCount,
    this.continuityPeriodFrom,
    this.continuityPeriodTo,
    this.allTimeScoreTotal,
    this.allTimeScoredDayCount,
    required this.periodFrom,
    required this.periodTo,
    required this.createdAt,
  });

  factory GutScoreRecord.fromMap(Map<String, dynamic> map, {String? docId}) {
    final rawDaily = map['dailyScores'];
    // Preserve calendar slots when a legacy value is malformed.
    final dailyScores = rawDaily is List ? rawDaily.take(7).map((value) => (InsightValues.integer(value) ?? 0).clamp(0, 100)).toList() : const <int>[];
    final rawContinuityDaily = map['continuityDailyScores'];
    final continuityDailyScores = rawContinuityDaily is List
        ? rawContinuityDaily.take(28).map((value) => (InsightValues.integer(value) ?? 0).clamp(0, 100)).toList()
        : const <int>[];

    return GutScoreRecord(
      id: docId ?? map['id'] ?? '',
      uid: map['uid'] ?? '',
      type: map['type'] ?? 'daily',
      scansCount: InsightValues.integer(map['scansCount']) ?? 0,
      mealsCount: InsightValues.integer(map['mealsCount']) ?? 0,
      symptomsCount: InsightValues.integer(map['symptomsCount']) ?? 0,
      dailyScores: dailyScores,
      scoredDayIndices: map['scoredDayIndices'] is List
          ? ((map['scoredDayIndices'] as List)
                .map(InsightValues.integer)
                .whereType<int>()
                .where((index) => index >= 0 && index < dailyScores.length && rawDaily is List && InsightValues.number(rawDaily[index]) != null)
                .toSet()
                .toList()
              ..sort())
          : null,
      continuityDailyScores: continuityDailyScores,
      continuityScoredDayIndices: map['continuityScoredDayIndices'] is List
          ? ((map['continuityScoredDayIndices'] as List)
                .map(InsightValues.integer)
                .whereType<int>()
                .where((index) => index >= 0 && index < continuityDailyScores.length && rawContinuityDaily is List && InsightValues.number(rawContinuityDaily[index]) != null)
                .toSet()
                .toList()
              ..sort())
          : null,
      continuityScansCount: InsightValues.integer(map['continuityScansCount']),
      continuityMealsCount: InsightValues.integer(map['continuityMealsCount']),
      continuitySymptomsCount: InsightValues.integer(map['continuitySymptomsCount']),
      continuityPeriodFrom: map['continuityPeriodFrom'] == null ? null : DateTimeUtils.parse(map['continuityPeriodFrom']),
      continuityPeriodTo: map['continuityPeriodTo'] == null ? null : DateTimeUtils.parse(map['continuityPeriodTo']),
      allTimeScoreTotal: InsightValues.integer(map['allTimeScoreTotal']),
      allTimeScoredDayCount: InsightValues.integer(map['allTimeScoredDayCount']),
      periodFrom: DateTimeUtils.parse(map['periodFrom']),
      periodTo: DateTimeUtils.parse(map['periodTo']),
      createdAt: DateTimeUtils.parse(map['createdAt']),
    );
  }

  final String id;
  final String uid;
  final String type; // 'daily' or 'weekly'
  final int scansCount;
  final int mealsCount;
  final int symptomsCount;
  final List<int> dailyScores;

  /// Explicit activity distinguishes a measured zero from an empty day.
  /// Legacy records infer activity from positive daily scores.
  final List<int>? scoredDayIndices;

  /// A rolling 28-calendar-day view for the ongoing score. Weekly fields above
  /// remain the source for independent weekly recaps and history.
  final List<int> continuityDailyScores;
  final List<int>? continuityScoredDayIndices;
  final int? continuityScansCount;
  final int? continuityMealsCount;
  final int? continuitySymptomsCount;
  final DateTime? continuityPeriodFrom;
  final DateTime? continuityPeriodTo;

  /// Aggregated daily scores across all saved weekly records. These fields
  /// preserve the headline average across calendar boundaries while the
  /// continuity fields above remain the recent 28-day trend.
  final int? allTimeScoreTotal;
  final int? allTimeScoredDayCount;
  final DateTime periodFrom;
  final DateTime periodTo;
  final DateTime createdAt;

  List<int> get scoredIndices =>
      scoredDayIndices ??
      [
        for (var i = 0; i < dailyScores.length; i++)
          if (dailyScores[i] > 0) i,
      ];
  List<int> get scoredScores => [for (final i in scoredIndices) dailyScores[i]];
  bool get hasScore => scoredIndices.isNotEmpty;
  int get scoredDayCount => scoredIndices.length;

  bool get hasContinuityData => continuityDailyScores.length == 28;
  List<int> get continuityScoredIndices => hasContinuityData
      ? (continuityScoredDayIndices ?? [
          for (var i = 0; i < continuityDailyScores.length; i++)
            if (continuityDailyScores[i] > 0) i,
        ])
      : scoredIndices;
  List<int> get continuityScoredScores => hasContinuityData
      ? [for (final i in continuityScoredIndices) continuityDailyScores[i]]
      : scoredScores;
  bool get hasContinuityScore => continuityScoredIndices.isNotEmpty;
  int get continuityScoredDayCount => continuityScoredIndices.length;
  int get continuityScanCount => continuityScansCount ?? scansCount;
  int get continuityMealCount => continuityMealsCount ?? mealsCount;
  int get continuitySymptomCount => continuitySymptomsCount ?? symptomsCount;

  bool get hasAllTimeData =>
      allTimeScoreTotal != null && allTimeScoredDayCount != null;
  int get allTimeScore => hasAllTimeData
      ? (allTimeScoredDayCount! == 0
            ? 0
            : (allTimeScoreTotal! / allTimeScoredDayCount!).round().clamp(0, 100).toInt())
      : continuityScore;
  bool get hasAllTimeScore => hasAllTimeData
      ? allTimeScoredDayCount! > 0
      : hasContinuityScore;
  int get allTimeDayCount =>
      allTimeScoredDayCount ?? continuityScoredDayCount;

  GutScoreRecord withAllTimeAggregate({
    required int scoreTotal,
    required int scoredDayCount,
  }) => GutScoreRecord(
    id: id,
    uid: uid,
    type: type,
    scansCount: scansCount,
    mealsCount: mealsCount,
    symptomsCount: symptomsCount,
    dailyScores: dailyScores,
    scoredDayIndices: scoredDayIndices,
    continuityDailyScores: continuityDailyScores,
    continuityScoredDayIndices: continuityScoredDayIndices,
    continuityScansCount: continuityScansCount,
    continuityMealsCount: continuityMealsCount,
    continuitySymptomsCount: continuitySymptomsCount,
    continuityPeriodFrom: continuityPeriodFrom,
    continuityPeriodTo: continuityPeriodTo,
    allTimeScoreTotal: scoreTotal,
    allTimeScoredDayCount: scoredDayCount,
    periodFrom: periodFrom,
    periodTo: periodTo,
    createdAt: createdAt,
  );

  /// Mean of measured daily scores, including genuine zero scores.
  int get gutScore {
    final scored = scoredScores;
    if (scored.isEmpty) return 0;
    return (scored.fold<int>(0, (a, b) => a + b) / scored.length).round().clamp(0, 100).toInt();
  }

  /// Ongoing score: mean of scored days in the rolling 28-day window.
  /// Legacy documents gracefully retain their weekly score until refreshed.
  int get continuityScore {
    if (!hasContinuityData) return gutScore;
    final scored = continuityScoredScores;
    if (scored.isEmpty) return 0;
    return (scored.fold<int>(0, (a, b) => a + b) / scored.length).round().clamp(0, 100).toInt();
  }

  Map<String, dynamic> toMap() => {
    'id': id,
    'uid': uid,
    'type': type,
    'scansCount': scansCount,
    'mealsCount': mealsCount,
    'symptomsCount': symptomsCount,
    'dailyScores': dailyScores,
    if (scoredDayIndices != null) 'scoredDayIndices': scoredDayIndices,
    'gutScore': gutScore,
    'hasGutScore': hasScore,
    if (continuityDailyScores.isNotEmpty) 'continuityDailyScores': continuityDailyScores,
    if (continuityScoredDayIndices != null) 'continuityScoredDayIndices': continuityScoredDayIndices,
    if (continuityScansCount != null) 'continuityScansCount': continuityScansCount,
    if (continuityMealsCount != null) 'continuityMealsCount': continuityMealsCount,
    if (continuitySymptomsCount != null) 'continuitySymptomsCount': continuitySymptomsCount,
    if (continuityPeriodFrom != null) 'continuityPeriodFrom': DateTimeUtils.toTimestamp(continuityPeriodFrom!),
    if (continuityPeriodTo != null) 'continuityPeriodTo': DateTimeUtils.toTimestamp(continuityPeriodTo!),
    if (hasContinuityData) 'continuityScore': continuityScore,
    if (hasContinuityData) 'hasContinuityScore': hasContinuityScore,
    if (hasAllTimeData) 'allTimeScoreTotal': allTimeScoreTotal,
    if (hasAllTimeData) 'allTimeScoredDayCount': allTimeScoredDayCount,
    if (hasAllTimeData) 'allTimeScore': allTimeScore,
    if (hasAllTimeData) 'hasAllTimeScore': hasAllTimeScore,
    'periodFrom': DateTimeUtils.toTimestamp(periodFrom),
    'periodTo': DateTimeUtils.toTimestamp(periodTo),
    'createdAt': DateTimeUtils.toTimestamp(createdAt),
  };

  @override
  List<Object?> get props => [id, uid, type, scansCount, mealsCount, symptomsCount, dailyScores, scoredDayIndices, continuityDailyScores, continuityScoredDayIndices, continuityScansCount, continuityMealsCount, continuitySymptomsCount, continuityPeriodFrom, continuityPeriodTo, allTimeScoreTotal, allTimeScoredDayCount, periodFrom, periodTo, createdAt];
}
