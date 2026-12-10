import 'dart:convert';

import 'package:gutgood/core/constants/app_strings.dart';
import 'package:gutgood/core/models/models.dart';
import 'package:gutgood/core/services/gut_score_calculator_service.dart';
import 'package:gutgood/core/utils/logger_service.dart';
import 'package:gutgood/features/insights/data/services/pattern_engine_service.dart';
import 'package:gutgood/features/insights/domain/models/food_pattern_summary.dart';
import 'package:gutgood/features/insights/domain/repositories/insight_repository.dart';
import 'package:gutgood/features/insights/domain/services/rule_based_insight_builder.dart';
import 'package:gutgood/features/insights/domain/utils/insight_eligibility.dart';
import 'package:gutgood/infrastructure/firebase/firestore/auth_firestore_service.dart';
import 'package:gutgood/infrastructure/firebase/firestore/gut_score_firestore_service.dart';
import 'package:gutgood/infrastructure/firebase/notification_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Refreshes Insights on the device using Firestore journal data and rules.
/// This path intentionally makes no AI/API calls and requires no Cloud Function.
class GenerateInsightUseCase {
  GenerateInsightUseCase({
    required InsightRepository insightRepository,
    required AuthFirestoreService authFirestoreService,
    required SharedPreferences prefs,
    required NotificationService notificationService,
    required PatternEngineService patternEngineService,
    GutScoreCalculatorService gutScoreCalculatorService = const GutScoreCalculatorService(),
    RuleBasedInsightBuilder insightBuilder = const RuleBasedInsightBuilder(),
    GutScoreFirestoreService? gutScoreFirestoreService,
  }) : _insightRepository = insightRepository,
       _authFirestoreService = authFirestoreService,
       _prefs = prefs,
       _notificationService = notificationService,
       _patternEngineService = patternEngineService,
       _gutScoreCalculatorService = gutScoreCalculatorService,
       _insightBuilder = insightBuilder,
       _gutScoreFirestoreService = gutScoreFirestoreService;

  final InsightRepository _insightRepository;
  final AuthFirestoreService _authFirestoreService;
  final SharedPreferences _prefs;
  final NotificationService _notificationService;
  final PatternEngineService _patternEngineService;
  final GutScoreCalculatorService _gutScoreCalculatorService;
  final RuleBasedInsightBuilder _insightBuilder;
  final GutScoreFirestoreService? _gutScoreFirestoreService;

  /// One confirmed meal is enough to start a personal food baseline.
  static const int minimumMealsForInitialInsight = 1;

  /// Symptoms add context to food-response patterns but are always optional.
  static const int minimumSymptomsForInitialInsight = 0;

  /// Keep the baseline window aligned with the pattern analysis window so
  /// previously logged meals continue to contribute to Insights.
  static const int initialInsightWindowDays = 30;

  static const _patternGenerationReportPrefix = 'last_pattern_generation_debug_';

  Future<void> savePatternGenerationDebugReport({String? uid, required PatternDiagnosticsReport report}) async {
    final key = '$_patternGenerationReportPrefix${uid?.trim().isNotEmpty == true ? uid!.trim() : 'guest'}';
    try {
      Map<String, dynamic>? previous;
      final previousJson = _prefs.getString(key);
      if (previousJson != null) {
        try {
          final decoded = jsonDecode(previousJson);
          if (decoded is Map<String, dynamic>) previous = decoded;
        } on FormatException {
          // Replace a corrupted old report with the new valid one below.
        }
      }
      var previousDetectorRun = previous?['previousDetectorRun'];
      if (previous?['stage'] == 'pattern_detector') {
        final previousDetector = previous?['detector'];
        previousDetectorRun = {
          'attemptedAt': previous?['attemptedAt'] ?? previous?['recordedAt'],
          'status': previous?['status'],
          'reason': previous?['reason'],
          if (previousDetector is Map<String, dynamic>)
            'result': {
              'rawCandidates': previousDetector['rawCandidateCount'] ?? 0,
              'groupedCandidates': previousDetector['coOccurrenceCollapsedCount'] ?? 0,
              'qualifiedPatterns': previousDetector['qualifiedPatternCount'] ?? 0,
            },
        };
      }
      final payload = <String, dynamic>{...report.toMap(), if (previousDetectorRun is Map<String, dynamic>) 'previousDetectorRun': previousDetectorRun};
      await _prefs.setString(key, jsonEncode(payload));
    } catch (error) {
      AppLogger.warning('Could not save the local pattern generation report: $error');
    }
  }

  Future<void> execute({bool force = false}) async {
    final stopwatch = Stopwatch()..start();
    final nowLocal = DateTime.now();
    final profile = await _authFirestoreService.getUserMetadata();
    final uid = profile?.uid.trim();
    if (profile?.insightsDisabled ?? false) {
      AppLogger.insights('Rule-based insight refresh skipped: Insights are disabled.');
      await savePatternGenerationDebugReport(
        uid: uid,
        report: PatternDiagnosticsReport.fromMap({
          'status': 'skipped',
          'stage': 'profile_check',
          'reason': 'Insights are disabled for this profile, so pattern generation did not run.',
          'recordedAt': nowLocal.toIso8601String(),
        }),
      );
      return;
    }

    const window = Duration(days: 30);
    final periodFrom = nowLocal.subtract(window);

    // Only fetch data needed for deterministic analytics. Chat history and AI
    // journal summaries are deliberately excluded from this pipeline.
    final baseData = await Future.wait<dynamic>([_insightRepository.getRecentMeals(periodFrom), _insightRepository.getRecentScans(periodFrom), _insightRepository.getRecentSymptoms(periodFrom)]);
    final fetchedMeals = baseData[0] as List<MealLog>;
    final fetchedScans = baseData[1] as List<ScanResult>;
    final fetchedSymptoms = baseData[2] as List<SymptomLog>;
    final candidateMeals = fetchedMeals.where((meal) => !meal.createdAt.isAfter(nowLocal) && !meal.eventTime.isAfter(nowLocal)).toList();
    final recentScans = fetchedScans.where((scan) => !scan.createdAt.isAfter(nowLocal)).toList();

    final allSymptoms = fetchedSymptoms.where((symptom) => !symptom.createdAt.isAfter(nowLocal) && !symptom.eventTime.isAfter(nowLocal)).toList();
    final symptoms = allSymptoms.where(isEligibleInsightSymptom).toList();

    // Readiness is based on recent accumulated food logs, not today's
    // activity. A single confirmed meal starts the baseline; symptoms are
    // optional context for the meal-response pattern detectors.
    final readinessStart = nowLocal.subtract(const Duration(days: initialInsightWindowDays));
    final readinessMeals = candidateMeals.where((meal) => !meal.createdAt.isBefore(readinessStart) && !meal.eventTime.isBefore(readinessStart)).toList();
    final readinessScans = recentScans.where((scan) => !scan.createdAt.isBefore(readinessStart)).toList();
    final confirmedReadinessMeals = confirmedFoodMeals(meals: readinessMeals, scans: readinessScans);
    final readinessScanMeals = standaloneScanRecords(meals: readinessMeals, scans: readinessScans).length;
    final readinessMealCount = confirmedReadinessMeals.length + readinessScanMeals;
    final readinessSymptoms = symptoms.where((symptom) => !symptom.createdAt.isBefore(readinessStart) && !symptom.eventTime.isBefore(readinessStart)).length;
    final personalizedReady = readinessMealCount > 0;
    final previousPatterns = await _insightRepository.getLatestPatterns();

    // A user can scan a product before the 30-day insight window and confirm
    // the meal later. Resolve only missing scan sources linked from this
    // bounded meal snapshot so the score can still use the source rating.
    final recentScanIds = recentScans.map((scan) => scan.scanId).toSet();
    final linkedScanIds = candidateMeals
        .where((meal) => meal.consumptionConfirmed == true)
        .map((meal) => meal.scanId?.trim())
        .whereType<String>()
        .where((id) => id.isNotEmpty && !recentScanIds.contains(id))
        .toSet()
        .toList();
    final linkedScans = linkedScanIds.isEmpty ? <ScanResult>[] : await _insightRepository.getScansByIds(linkedScanIds);
    final scans = [...recentScans, ...linkedScans.where((scan) => !scan.createdAt.isAfter(nowLocal))];
    final meals = confirmedFoodMeals(meals: candidateMeals, scans: scans);
    final standaloneScans = standaloneScanRecords(meals: meals, scans: scans);
    final foodPatternSummary = FoodPatternSummary.fromLogs(meals: candidateMeals, scans: scans, now: nowLocal);

    // PatternEngineService uses structured symptoms only for meal-symptom
    // patterns. Reuse the fetched journal snapshot to avoid repeating history
    // reads. saveInsight writes the insight and pattern_data/latest in one batch,
    // so skip the engine's separate write.
    final patterns = personalizedReady ? await _patternEngineService.runAnalysis(mealData: meals, symptomData: symptoms, scanData: scans, persistResults: false) : <BodyPattern>[];

    final engineDiagnostics = _patternEngineService is PatternGenerationDiagnosticsSource ? (_patternEngineService as PatternGenerationDiagnosticsSource).lastPatternGenerationDiagnostics : null;
    final engineDiagMap = engineDiagnostics?.toMap();
    await savePatternGenerationDebugReport(
      uid: uid,
      report: PatternDiagnosticsReport.fromMap({
        'status': personalizedReady ? (patterns.isEmpty ? 'completed_no_patterns' : 'completed_with_patterns') : 'skipped_readiness',
        'stage': personalizedReady ? 'pattern_detector' : 'readiness_gate',
        'reason': personalizedReady
            ? (engineDiagMap?['reason'] as String?) ?? (patterns.isEmpty ? 'The detector returned no patterns.' : 'The detector returned patterns.')
            : 'No confirmed meal has been logged yet; food pattern detection will start with the first meal.',
        'recordedAt': nowLocal.toIso8601String(),
        'analysisWindowDays': 30,
        'readiness': {
          'mealCount': readinessMealCount,
          'mealTarget': minimumMealsForInitialInsight,
          'eligibleSymptomCount': readinessSymptoms,
          'symptomTarget': minimumSymptomsForInitialInsight,
          'windowDays': initialInsightWindowDays,
          'personalizedReady': personalizedReady,
        },
        'inputSummary': {
          'confirmedMealsInAnalysisWindow': meals.length + standaloneScans.length,
          'eligibleSymptomsInAnalysisWindow': symptoms.length,
          'scansInAnalysisWindow': scans.length,
          'allSymptomsInAnalysisWindow': allSymptoms.length,
        },
        'detector': engineDiagMap ?? {'status': personalizedReady ? 'completed' : 'not_run', 'qualifiedPatternCount': patterns.length},
      }),
    );

    final isSaturday = nowLocal.weekday == DateTime.saturday;
    final currentWeekStart = GutScoreCalculatorService.startOfLocalWeek(nowLocal);
    final recapWeekStart = isSaturday ? currentWeekStart : DateTime(currentWeekStart.year, currentWeekStart.month, currentWeekStart.day - 7);
    final recapWeekEndExclusive = isSaturday ? nowLocal.add(const Duration(microseconds: 1)) : currentWeekStart;
    final recapWeekEnd = recapWeekEndExclusive.subtract(const Duration(microseconds: 1));

    final weekMeals = meals.where((meal) {
      final eventTime = meal.eventTime.toLocal();
      return !eventTime.isBefore(recapWeekStart) && eventTime.isBefore(recapWeekEndExclusive);
    }).toList();
    final weekSymptoms = symptoms.where((symptom) {
      final eventTime = symptom.eventTime.toLocal();
      return !eventTime.isBefore(recapWeekStart) && eventTime.isBefore(recapWeekEndExclusive);
    }).toList();
    final weekScans = scans.where((scan) {
      final createdAt = scan.createdAt.toLocal();
      return !createdAt.isBefore(recapWeekStart) && createdAt.isBefore(recapWeekEndExclusive);
    }).toList();

    final latestRecord = await _gutScoreFirestoreService?.getLatestGutScore();
    final calculatedRecapRecord = _gutScoreCalculatorService.calculateWeeklyRecord(
      uid: profile?.uid ?? '',
      scans: scans,
      symptoms: symptoms,
      meals: meals,
      asOf: recapWeekEnd,
      recordedThrough: nowLocal,
    );
    final completedWeekRecord = latestRecord != null && latestRecord.uid == (profile?.uid ?? '') && latestRecord.periodFrom.isAtSameMomentAs(recapWeekStart) ? latestRecord : calculatedRecapRecord;
    var weeklyRecap = _gutScoreCalculatorService.calculateWeeklyRecap(
      recentScans: weekScans,
      recentSymptoms: weekSymptoms,
      recentMeals: weekMeals,
      weeklyTrend: completedWeekRecord.dailyScores,
      scoredDayIndices: completedWeekRecord.scoredDayIndices,
      periodFrom: recapWeekStart,
      periodTo: DateTime(recapWeekStart.year, recapWeekStart.month, recapWeekStart.day + 7).subtract(const Duration(microseconds: 1)),
    );

    if (!personalizedReady && (weeklyRecap.foodsLogged ?? 0) == 0 && weeklyRecap.scoredDayCount == 0) {
      AppLogger.insights('Weekly recap deferred: no qualifying weekly food or score data.');
      return;
    }
    if (weekSymptoms.isEmpty) {
      weeklyRecap = weeklyRecap.copyWith(stats: [...weeklyRecap.stats, 'No symptom check-ins recorded']);
    }

    // Keep the current score separate from the completed-week recap. A
    // deterministic journal refresh remains the score source of truth.
    var currentRecord = _gutScoreCalculatorService.calculateWeeklyRecord(uid: profile?.uid ?? '', scans: scans, symptoms: symptoms, meals: meals, asOf: nowLocal);
    final hasCurrentScore = latestRecord != null && latestRecord.uid == currentRecord.uid && latestRecord.periodFrom.isAtSameMomentAs(currentRecord.periodFrom);
    final hasCurrentAllTimeScore = hasCurrentScore && latestRecord.hasAllTimeData;
    if (!hasCurrentScore && latestRecord?.hasAllTimeData == true) {
      // Carry the persisted all-time aggregate into the new week, replacing
      // the previous week's daily contribution with this week's values.
      final previousWeekScores = latestRecord!.scoredScores;
      final currentWeekScores = currentRecord.scoredScores;
      final priorTotal = latestRecord.allTimeScoreTotal! - previousWeekScores.fold<int>(0, (sum, value) => sum + value);
      final priorDays = latestRecord.allTimeScoredDayCount! - previousWeekScores.length;
      currentRecord = currentRecord.withAllTimeAggregate(scoreTotal: priorTotal + currentWeekScores.fold<int>(0, (sum, value) => sum + value), scoredDayCount: priorDays + currentWeekScores.length);
    }
    final scoreRecord = hasCurrentAllTimeScore ? latestRecord : currentRecord;

    var insight = _insightBuilder.build(
      uid: profile?.uid,
      patterns: patterns,
      sampleSizes: SampleSizes(meals: meals.length, symptoms: symptoms.length, scans: standaloneScans.length),
      weeklyRecap: weeklyRecap,
      gutScore: scoreRecord.allTimeScore,
      hasGutScore: scoreRecord.hasAllTimeScore,
      periodFrom: periodFrom.toUtc(),
      periodTo: nowLocal.toUtc(),
      updatedAt: nowLocal,
    );

    if (!personalizedReady) {
      final history = await _insightRepository.getInsightHistory();
      final existing = history.where((item) => item.status == AIInsight.statusReady).firstOrNull;
      insight = existing != null
          ? existing.copyWith(firestoreId: RuleBasedInsightBuilder.latestDocumentId, weeklyRecap: weeklyRecap, updatedAt: nowLocal)
          : insight.copyWith(status: AIInsight.statusInsufficientData);
    }

    if ((await _authFirestoreService.getUserMetadata())?.uid != profile?.uid) {
      AppLogger.insights('Cancelled rule-based insight save because the active user changed during generation.');
      return;
    }

    // The journal writer normally refreshes this score as logs arrive. Seed a
    // missing/new-week score here as well, without overwriting a current-week
    // server snapshot that may be fresher than an offline journal read.
    if (!hasCurrentAllTimeScore && profile != null && _gutScoreFirestoreService != null) {
      try {
        await _gutScoreFirestoreService.saveGutScore(currentRecord);
      } catch (error) {
        AppLogger.warning('Could not persist the current GutGood score: $error');
      }
    }

    // The repository uses the stable `rule_based_latest` document ID, so
    // refreshes update one current snapshot instead of growing AI history.
    await _insightRepository.saveInsight(insight);
    await _notifyForUpdatedInsights(profile: profile, insight: insight, previousPatterns: previousPatterns, currentPatterns: patterns, foodPatterns: foodPatternSummary);
    final scoreText = scoreRecord.hasAllTimeScore ? scoreRecord.allTimeScore.toString() : 'n/a';
    AppLogger.insights(
      'Rule-based Insights refreshed: meals=${meals.length}, symptoms=${symptoms.length}, patterns=${patterns.length}, score=$scoreText, forced=$force, elapsed=${stopwatch.elapsedMilliseconds}ms.',
    );
  }

  Future<void> _notifyForUpdatedInsights({
    required UserProfile? profile,
    required AIInsight insight,
    required List<BodyPattern> previousPatterns,
    required List<BodyPattern> currentPatterns,
    required FoodPatternSummary foodPatterns,
  }) async {
    final preferences = profile?.notifPrefs ?? const NotificationPreferences();
    final enableAll = (profile == null ? true : preferences.enableAll) && (_prefs.getBool('notif_enable_all') ?? true);
    if (!enableAll || insight.status != AIInsight.statusReady) return;

    final uid = profile?.uid.trim().isNotEmpty == true ? profile!.uid.trim() : 'guest';
    final pendingKey = 'pending_pattern_alerts_$uid';
    final deliveredKey = 'delivered_pattern_alert_fingerprints_$uid';
    final summaryFingerprintKey = 'last_insight_summary_fingerprint_$uid';

    final summaryFingerprint = _summaryFingerprint(insight, currentPatterns, foodPatterns);
    final patternAlertsEnabled = (profile == null ? true : preferences.patternAlerts) && (_prefs.getBool('notif_pattern_alerts') ?? _prefs.getBool('notif_insight_updates') ?? true);
    final summariesEnabled = (profile == null ? true : preferences.insightSummaries) && (_prefs.getBool('notif_insight_summaries') ?? _prefs.getBool('notif_insight_updates') ?? true);

    final deliveredFingerprints = _readStringSet(deliveredKey);
    final pending = <PatternAlertCandidate>[];
    if (!patternAlertsEnabled) {
      await _prefs.remove(pendingKey);
    } else {
      final pendingFingerprints = <String>{};
      for (final alert in _readPendingAlerts(pendingKey)) {
        final fingerprint = alert.fingerprint;
        if (fingerprint.isEmpty || deliveredFingerprints.contains(fingerprint) || !pendingFingerprints.add(fingerprint)) continue;
        pending.add(alert);
      }
      final previousKeys = previousPatterns.map(_patternKey).toSet();
      final candidates = [
        ...currentPatterns.where((pattern) => _isNotificationWorthy(pattern) && !previousKeys.contains(_patternKey(pattern))).map(_candidateForBodyPattern),
        ..._foodPatternCandidates(foodPatterns),
      ];

      for (final candidate in candidates) {
        final fingerprint = candidate.fingerprint;
        if (fingerprint.isEmpty || deliveredFingerprints.contains(fingerprint) || !pendingFingerprints.add(fingerprint)) continue;
        pending.add(candidate);
      }
      if (pending.isNotEmpty) {
        await _prefs.setString(pendingKey, jsonEncode(pending.map((e) => e.toJson()).toList()));
      }
    }

    var patternNotificationSent = false;
    final failedCandidates = <PatternAlertCandidate>[];
    for (final candidate in pending.toList()) {
      final fingerprint = candidate.fingerprint;
      if (fingerprint.isEmpty) continue;
      try {
        await _notificationService.showPatternAlert(
          body: candidate.body.isNotEmpty ? candidate.body : AppStrings.notifPatternAlertBody,
          details: candidate.details,
          notificationKey: '$uid:$fingerprint',
        );
        deliveredFingerprints.add(fingerprint);
        await _prefs.setString(deliveredKey, jsonEncode(deliveredFingerprints.toList()));
        pending.remove(candidate);
        if (pending.isEmpty) {
          await _prefs.remove(pendingKey);
        } else {
          await _prefs.setString(pendingKey, jsonEncode(pending.map((e) => e.toJson()).toList()));
        }
        patternNotificationSent = true;
      } catch (error) {
        AppLogger.warning('Could not show pattern alert $fingerprint: $error');
        failedCandidates.add(candidate);
      }
    }
    if (patternAlertsEnabled && failedCandidates.isNotEmpty) {
      await _prefs.setString(pendingKey, jsonEncode(failedCandidates.map((e) => e.toJson()).toList()));
    } else {
      await _prefs.remove(pendingKey);
    }

    // A specific pattern message covers the same generation. Keep its summary
    // fingerprint so a later refresh does not send a duplicate generic alert.
    if (patternNotificationSent) {
      await _prefs.setString(summaryFingerprintKey, summaryFingerprint);
      return;
    }
    if (patternAlertsEnabled && failedCandidates.isNotEmpty) return;

    if (!summariesEnabled || _prefs.getString(summaryFingerprintKey) == summaryFingerprint) return;
    try {
      await _notificationService.showInsightSummaryNotification();
      await _prefs.setString(summaryFingerprintKey, summaryFingerprint);
    } catch (error) {
      AppLogger.warning('Could not show an updated insight summary: $error');
    }
  }

  bool _isNotificationWorthy(BodyPattern pattern) => pattern.frequency >= 3 && (pattern.confidence.toLowerCase() == 'medium' || pattern.confidence.toLowerCase() == 'high');

  String _patternKey(BodyPattern pattern) => '${pattern.type}|${pattern.trigger}|${pattern.reaction}';

  String _summaryFingerprint(AIInsight insight, List<BodyPattern> patterns, FoodPatternSummary foodPatterns) => jsonEncode({
    'status': insight.status,
    'topInsight': [insight.topInsight?.title, insight.topInsight?.type, insight.topInsight?.involvedFoods],
    'patterns': patterns.map(_patternKey).toList()..sort(),
    'foodPatterns': _foodPatternCandidates(foodPatterns).map((candidate) => candidate.fingerprint).toList()..sort(),
  });

  List<PatternAlertCandidate> _readPendingAlerts(String key) {
    final raw = _prefs.getString(key);
    if (raw == null) return [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return [];
      return decoded.whereType<Map>().map((m) => PatternAlertCandidate.fromMap(Map<String, dynamic>.from(m))).where((candidate) => candidate.isValid).toList();
    } catch (_) {
      return [];
    }
  }

  Set<String> _readStringSet(String key) {
    final raw = _prefs.getString(key);
    if (raw == null) return {};
    try {
      final decoded = jsonDecode(raw);
      return decoded is List ? decoded.whereType<String>().toSet() : {};
    } catch (_) {
      return {};
    }
  }

  PatternAlertCandidate _candidateForBodyPattern(BodyPattern pattern) {
    final summary = InsightSummary(
      id: pattern.id,
      title: pattern.trigger.isNotEmpty ? pattern.trigger : pattern.type,
      description: pattern.description,
      type: pattern.type,
      domain: pattern.type,
      observation: pattern.reaction,
      involvedFoods: pattern.involvedFoods,
      strength: pattern.confidence,
      frequency: pattern.frequency,
      evidenceRatio: pattern.evidenceRatio,
      positiveCount: pattern.positiveCount,
      negativeCount: pattern.negativeCount,
    );
    final details = NoticingDetailArgs(summary: summary, pattern: pattern);
    final observation = pattern.description.trim().isNotEmpty ? pattern.description.trim() : 'Your logs show a repeated ${pattern.reaction.toLowerCase()} pattern around ${pattern.trigger}.';
    return PatternAlertCandidate(fingerprint: 'body:${_patternKey(pattern)}', body: 'We noticed something. $observation', details: details);
  }

  List<PatternAlertCandidate> _foodPatternCandidates(FoodPatternSummary foodPatterns) {
    if (!foodPatterns.isReady) return [];
    final recentMeals = foodPatterns.meals.take(3).toList(growable: false);
    if (recentMeals.length < 3) return [];
    final candidates = <PatternAlertCandidate>[];

    void addFoodObservation({required String label, required int count, required String kind}) {
      if (count > 1) return;
      final observation = count == 1 ? '$label showed up in just 1 of your last 3 meals.' : '$label did not show up in your last 3 meals.';
      final summary = InsightSummary(
        title: 'Your Food Patterns',
        description: observation,
        observation: observation,
        type: FoodPatternSummary.domain,
        domain: FoodPatternSummary.domain,
        frequency: count,
      );
      candidates.add(
        PatternAlertCandidate(
          fingerprint: 'food:$kind:$count/3',
          body: 'We noticed something. $observation',
          details: NoticingDetailArgs(summary: summary),
        ),
      );
    }

    addFoodObservation(label: 'Fiber', count: recentMeals.where((meal) => meal.includesFiber).length, kind: 'fiber');
    addFoodObservation(label: 'Protein', count: recentMeals.where((meal) => meal.includesProtein).length, kind: 'protein');

    final mealsWithIngredients = recentMeals.where((meal) => meal.hasIngredientData).toList(growable: false);
    if (mealsWithIngredients.length == 3) {
      final addedSugarMeals = mealsWithIngredients.where((meal) => meal.addedSugarIngredients.isNotEmpty).length;
      if (addedSugarMeals >= 2) {
        final observation = 'Ingredient details listed added-sugar ingredients in $addedSugarMeals of your last 3 meals.';
        final summary = InsightSummary(
          title: 'Your Food Patterns',
          description: observation,
          observation: observation,
          type: FoodPatternSummary.domain,
          domain: FoodPatternSummary.domain,
          frequency: addedSugarMeals,
        );
        candidates.add(
          PatternAlertCandidate(
            fingerprint: 'food:added_sugar:$addedSugarMeals/3',
            body: 'We noticed something. $observation',
            details: NoticingDetailArgs(summary: summary),
          ),
        );
      }
    }

    final scansWithSaltLevels = recentMeals
        .map((meal) => meal.scan)
        .where((scan) => scan != null && !scan.nutritionEstimated && {'low', 'moderate', 'medium', 'high'}.contains(scan.nutrientLevels?.salt.toLowerCase()))
        .whereType<ScanResult>()
        .take(3)
        .toList(growable: false);
    if (scansWithSaltLevels.length == 3) {
      final highSaltScans = scansWithSaltLevels.where((scan) => scan.nutrientLevels?.salt.toLowerCase() == 'high').length;
      if (highSaltScans >= 2) {
        final observation = 'Salt was marked high on $highSaltScans of your last 3 scans with nutrition data.';
        final summary = InsightSummary(
          title: 'Your Food Patterns',
          description: observation,
          observation: observation,
          type: FoodPatternSummary.domain,
          domain: FoodPatternSummary.domain,
          frequency: highSaltScans,
        );
        candidates.add(
          PatternAlertCandidate(
            fingerprint: 'food:salt_high:$highSaltScans/3',
            body: 'We noticed something. $observation',
            details: NoticingDetailArgs(summary: summary),
          ),
        );
      }
    }

    final scansWithCompleteIngredientData = recentMeals.map((meal) => meal.scan).where((scan) => scan?.additiveDataReliable == true).whereType<ScanResult>().take(3).toList(growable: false);
    if (scansWithCompleteIngredientData.length == 3) {
      final scansWithAdditives = scansWithCompleteIngredientData.where((scan) => scan.additiveItems.isNotEmpty).length;
      if (scansWithAdditives >= 2) {
        final observation = 'Additives were listed on $scansWithAdditives of your last 3 scans with complete ingredient data.';
        final summary = InsightSummary(
          title: 'Your Food Patterns',
          description: observation,
          observation: observation,
          type: FoodPatternSummary.domain,
          domain: FoodPatternSummary.domain,
          frequency: scansWithAdditives,
        );
        candidates.add(
          PatternAlertCandidate(
            fingerprint: 'food:additives:$scansWithAdditives/3',
            body: 'We noticed something. $observation',
            details: NoticingDetailArgs(summary: summary),
          ),
        );
      }
    }

    final processedScans = recentMeals
        .map((meal) => meal.scan)
        .where((scan) => scan != null && (scan.novaGroup == '3' || scan.novaGroup == '4'))
        .whereType<ScanResult>()
        .take(3)
        .toList(growable: false);
    if (processedScans.length >= 3) {
      final processedFoodNames = processedScans.map((scan) => scan.productName.trim()).where((name) => name.isNotEmpty).take(5).toList(growable: false);
      final count = processedScans.length;
      final observation = '$count highly processed foods appeared in your recent scans.';
      final summary = InsightSummary(
        title: 'Food Choice Patterns',
        description: observation,
        observation: observation,
        type: FoodPatternSummary.domain,
        domain: FoodPatternSummary.domain,
        involvedFoods: processedFoodNames,
        frequency: count,
      );
      candidates.add(
        PatternAlertCandidate(
          fingerprint: 'food:processed_scans:$count',
          body: 'We noticed something. $observation',
          details: NoticingDetailArgs(summary: summary),
        ),
      );
    }

    return candidates;
  }
}
