import 'dart:async';

import 'package:gutgood/core/models/models.dart';
import 'package:gutgood/features/insights/domain/repositories/insight_repository.dart';
import 'package:gutgood/infrastructure/firebase/firestore/history_firestore_service.dart';
import 'package:gutgood/infrastructure/firebase/firestore/insight_firestore_service.dart';
import 'package:rxdart/rxdart.dart';

class InsightRepositoryImpl implements InsightRepository {
  InsightRepositoryImpl({
    required HistoryFirestoreService historyFirestoreService,
    required InsightFirestoreService insightFirestoreService,
  }) : _historyFirestoreService = historyFirestoreService,
       _insightFirestoreService = insightFirestoreService;

  final HistoryFirestoreService _historyFirestoreService;
  final InsightFirestoreService _insightFirestoreService;

  @override
  Future<List<AIInsight>> getInsightHistory() async => _insightFirestoreService.getInsightsHistory();

  @override
  Future<void> saveInsight(AIInsight insight) async {
    final savedId = await _insightFirestoreService.saveInsights(insight, useServerTimestamp: insight.origin == AIInsight.originRuleBased);
    if (savedId == null) throw StateError('Insight was not saved for the active user.');
  }

  @override
  Future<bool> saveAiInterpretation(AIInsight insight, InsightAiInterpretation interpretation) async {
    final uid = insight.uid;
    final insightId = insight.firestoreId;
    final periodTo = insight.periodTo;
    if (uid == null || uid.isEmpty || insightId == null || periodTo == null || insight.origin != AIInsight.originRuleBased) return false;
    return _insightFirestoreService.saveAiInterpretation(uid: uid, insightId: insightId, expectedPeriodTo: periodTo, interpretation: interpretation);
  }

  @override
  Future<bool> savePatternDetailExplanation(AIInsight insight, BodyPattern pattern, PatternDetailExplanation explanation) async {
    final uid = insight.uid;
    final insightId = insight.firestoreId;
    final periodTo = insight.periodTo;
    if (uid == null || uid.isEmpty || insightId == null || periodTo == null || insight.origin != AIInsight.originRuleBased) return false;
    return _insightFirestoreService.savePatternDetailExplanation(
      uid: uid,
      insightId: insightId,
      expectedPeriodTo: periodTo,
      pattern: pattern,
      explanation: explanation,
    );
  }

  @override
  Future<void> markAlertsAsRead(List<String> alertIds) async {
    await _insightFirestoreService.markAlertsAsRead(alertIds);
  }

  @override
  Future<void> saveHealthAlert(HealthAlert alert) async {
    await _insightFirestoreService.saveHealthAlert(alert);
  }

  @override
  Stream<InsightsDashboardState> getDashboardStateStream() => Rx.combineLatest4(
    _insightFirestoreService.getLatestInsightsStream(),
    _insightFirestoreService.getPatternDataStream(),
    _insightFirestoreService.getHealthAlertsStream(),
    // Single-doc counters read replaces three full-collection live snapshots.
    _historyFirestoreService.watchHistoryCounts(),
    (AIInsight? latestInsight, List<BodyPattern> patterns, List<HealthAlert> alerts, HistoryCounts counts) =>
        InsightsDashboardState(latestInsight: latestInsight, patterns: patterns, alerts: alerts, totalMeals: counts.meals, totalSymptoms: counts.symptoms, totalScans: counts.scans),
  ).distinct();

  @override
  Future<List<MealLog>> getRecentMeals(DateTime since) async => _historyFirestoreService.getRecentMealLogs(since: since, throwOnError: true);

  @override
  Future<List<SymptomLog>> getRecentSymptoms(DateTime since) async => _historyFirestoreService.getRecentSymptomLogs(since: since, throwOnError: true);

  @override
  Future<List<ScanResult>> getRecentScans(DateTime since) async => _historyFirestoreService.getRecentScans(since: since, throwOnError: true);

  @override
  Future<List<ScanResult>> getScansByIds(List<String> scanIds) async {
    final ids = scanIds.map((id) => id.trim()).where((id) => id.isNotEmpty).toSet();
    final scans = await Future.wait(ids.map((id) => _historyFirestoreService.getScanById(id, throwOnError: true)));
    return scans.whereType<ScanResult>().toList();
  }

  @override
  Future<List<BodyPattern>> getLatestPatterns() async => _insightFirestoreService.getLatestPatterns();
}
