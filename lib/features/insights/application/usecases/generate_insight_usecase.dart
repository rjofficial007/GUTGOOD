import 'dart:convert';

import 'package:gutgood/core/constants/app_strings.dart';
import 'package:gutgood/core/models/models.dart';
import 'package:gutgood/core/services/gut_score_calculator_service.dart';
import 'package:gutgood/core/utils/logger_service.dart';
import 'package:gutgood/features/insights/data/services/pattern_engine_service.dart';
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

  /// Confirmed food logs needed before the first personalized Insight can run.
  static const int minimumMealsForInitialInsight = 3;

  /// User-reported symptom check-ins needed before the first personalized Insight.
  static const int minimumSymptomsForInitialInsight = 1;

  /// Logs can accumulate across days; they do not all need to be entered today.
  static const int initialInsightWindowDays = 7;

  /// The cooldown is local to the signed-in user and device. Keeping it in
  /// preferences avoids a Firestore read just to decide whether to refresh.
  bool hasGeneratedToday(String uid, {DateTime? at, bool personalized = true}) =>
      _prefs.getString(personalized ? _generationDayPreferenceKey(uid) : 'last_weekly_recap_generation_$uid') == _localDayKey(at ?? DateTime.now());

  Future<void> clearDailyRefreshCooldown(String uid, {bool personalized = true}) =>
      _prefs.remove(personalized ? _generationDayPreferenceKey(uid) : 'last_weekly_recap_generation_$uid');

  static const _patternGenerationReportPrefix = 'last_pattern_generation_debug_';

  Future<void> savePatternGenerationDebugReport({String? uid, required Map<String, dynamic> report}) async {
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
      final payload = <String, dynamic>{
        'recordedAt': DateTime.now().toIso8601String(),
        ...report,
        if (previousDetectorRun is Map<String, dynamic>) 'previousDetectorRun': previousDetectorRun,
      };
      await _prefs.setString(key, jsonEncode(payload));
    } catch (error) {
      AppLogger.warning('Could not save the local pattern generation report: $error');
    }
  }

  Map<String, dynamic>? getLastPatternGenerationDebugReport(String? uid) {
    final key = '$_patternGenerationReportPrefix${uid?.trim().isNotEmpty == true ? uid!.trim() : 'guest'}';
    final json = _prefs.getString(key);
    if (json == null || json.isEmpty) return null;
    try {
      final decoded = jsonDecode(json);
      return decoded is Map<String, dynamic> ? decoded : null;
    } on FormatException {
      return null;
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
        report: {
          'status': 'skipped',
          'stage': 'profile_check',
          'reason': 'Insights are disabled for this profile, so pattern generation did not run.',
          'attemptedAt': nowLocal.toIso8601String(),
        },
      );
      return;
    }

    final localDayKey = _localDayKey(nowLocal);

    const window = Duration(days: 30);
    final periodFrom = nowLocal.subtract(window);

    // Only fetch data needed for deterministic analytics. Chat history and AI
    // journal summaries are deliberately excluded from this pipeline.
    final baseData = await Future.wait([
      _insightRepository.getRecentMeals(periodFrom),
      _insightRepository.getRecentScans(periodFrom),
    ]);
    final fetchedMeals = baseData[0] as List<MealLog>;
    final fetchedScans = baseData[1] as List<ScanResult>;
    final candidateMeals = fetchedMeals.where((meal) => !meal.createdAt.isAfter(nowLocal) && !meal.eventTime.isAfter(nowLocal)).toList();
    final recentScans = fetchedScans.where((scan) => !scan.createdAt.isAfter(nowLocal)).toList();

    final fetchedSymptoms = await _insightRepository.getRecentSymptoms(periodFrom);
    final allSymptoms = fetchedSymptoms.where((symptom) => !symptom.createdAt.isAfter(nowLocal) && !symptom.eventTime.isAfter(nowLocal)).toList();
    final symptoms = allSymptoms.where(isEligibleInsightSymptom).toList();

    // Readiness is based on recent accumulated logs, not today's activity.
    // The refresh itself remains capped at once per local day above.
    final readinessStart = nowLocal.subtract(const Duration(days: initialInsightWindowDays));
    final readinessMeals = candidateMeals
        .where((meal) => !meal.createdAt.isBefore(readinessStart) && !meal.eventTime.isBefore(readinessStart))
        .toList();
    final readinessScans = recentScans.where((scan) => !scan.createdAt.isBefore(readinessStart)).toList();
    final confirmedReadinessMeals = confirmedFoodMeals(meals: readinessMeals, scans: readinessScans);
    final readinessScanMeals = standaloneScanRecords(meals: readinessMeals, scans: readinessScans).length;
    final readinessMealCount = confirmedReadinessMeals.length + readinessScanMeals;
    final readinessSymptoms = symptoms.where((symptom) => !symptom.createdAt.isBefore(readinessStart) && !symptom.eventTime.isBefore(readinessStart)).length;
    final personalizedReady = readinessMealCount >= minimumMealsForInitialInsight &&
        readinessSymptoms >= minimumSymptomsForInitialInsight;
    final generationPreferenceKey = uid == null || uid.isEmpty
        ? null
        : personalizedReady ? _generationDayPreferenceKey(uid) : 'last_weekly_recap_generation_$uid';
    if (generationPreferenceKey != null && _prefs.getString(generationPreferenceKey) == localDayKey) {
      AppLogger.insights('Refresh skipped: this refresh path already ran today.');
      await savePatternGenerationDebugReport(
        uid: uid,
        report: {
          'status': 'skipped',
          'stage': 'daily_refresh_guard',
          'reason': 'This Insight refresh path already ran today. The pattern detector was not called again.',
          'attemptedAt': nowLocal.toIso8601String(),
          'readiness': {
            'mealCount': readinessMealCount,
            'mealTarget': minimumMealsForInitialInsight,
            'eligibleSymptomCount': readinessSymptoms,
            'symptomTarget': minimumSymptomsForInitialInsight,
            'windowDays': initialInsightWindowDays,
            'personalizedReady': personalizedReady,
          },
        },
      );
      return;
    }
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

    // PatternEngineService uses structured symptoms only for meal-symptom
    // patterns. Reuse the fetched journal snapshot to avoid repeating history
    // reads. saveInsight writes the insight and pattern_data/latest in one batch,
    // so skip the engine's separate write.
    final patterns = personalizedReady
        ? await _patternEngineService.runAnalysis(mealData: meals, symptomData: symptoms, scanData: scans, persistResults: false)
        : <BodyPattern>[];

    final engineDiagnostics = _patternEngineService is PatternGenerationDiagnosticsSource
        ? (_patternEngineService as PatternGenerationDiagnosticsSource).lastPatternGenerationDiagnostics
        : null;
    await savePatternGenerationDebugReport(
      uid: uid,
      report: {
        'status': personalizedReady ? (patterns.isEmpty ? 'completed_no_patterns' : 'completed_with_patterns') : 'skipped_readiness',
        'stage': personalizedReady ? 'pattern_detector' : 'readiness_gate',
        'reason': personalizedReady
            ? (engineDiagnostics?['reason'] as String?) ?? (patterns.isEmpty ? 'The detector returned no patterns.' : 'The detector returned patterns.')
            : 'The initial personalization threshold was not met, so the pattern detector did not run.',
        'attemptedAt': nowLocal.toIso8601String(),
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
        'detector': engineDiagnostics ?? {
          'status': personalizedReady ? 'completed' : 'not_run',
          'qualifiedPatternCount': patterns.length,
        },
      },
    );

    final isSaturday = nowLocal.weekday == DateTime.saturday;
    final currentWeekStart = GutScoreCalculatorService.startOfLocalWeek(nowLocal);
    final recapWeekStart = isSaturday
        ? currentWeekStart
        : DateTime(currentWeekStart.year, currentWeekStart.month, currentWeekStart.day - 7);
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
    final completedWeekRecord = latestRecord != null && latestRecord.uid == (profile?.uid ?? '') &&
        latestRecord.periodFrom.isAtSameMomentAs(recapWeekStart)
        ? latestRecord
        : calculatedRecapRecord;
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
    final currentRecord = _gutScoreCalculatorService.calculateWeeklyRecord(
      uid: profile?.uid ?? '',
      scans: scans,
      symptoms: symptoms,
      meals: meals,
      asOf: nowLocal,
    );
    final hasCurrentScore = latestRecord != null &&
        latestRecord.uid == currentRecord.uid &&
        latestRecord.periodFrom.isAtSameMomentAs(currentRecord.periodFrom);
    final scoreRecord = hasCurrentScore ? latestRecord : currentRecord;

    var insight = _insightBuilder.build(
      uid: profile?.uid,
      patterns: patterns,
      sampleSizes: SampleSizes(meals: meals.length, symptoms: symptoms.length, scans: standaloneScans.length),
      weeklyRecap: weeklyRecap,
      gutScore: scoreRecord.gutScore,
      hasGutScore: scoreRecord.hasScore,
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
    if (!hasCurrentScore && profile != null && _gutScoreFirestoreService != null) {
      try {
        await _gutScoreFirestoreService.saveGutScore(currentRecord);
      } catch (error) {
        AppLogger.warning('Could not persist the current GutGood score: $error');
      }
    }

    // The repository uses the stable `rule_based_latest` document ID, so
    // refreshes update one current snapshot instead of growing AI history.
    await _insightRepository.saveInsight(insight);
    if (generationPreferenceKey != null) {
      try {
        await _prefs.setString(generationPreferenceKey, localDayKey);
        if (personalizedReady && uid != null) {
          await _prefs.setString('last_weekly_recap_generation_$uid', localDayKey);
        }
      } catch (error) {
        AppLogger.warning('Could not persist the local daily Insight refresh limit: $error');
      }
    }
    if (personalizedReady) await _notifyForNewPatterns(profile, previousPatterns, patterns, nowLocal);
    await _notifyForWeeklySummary(profile, weeklyRecap, recapWeekStart, nowLocal);

    final scoreText = scoreRecord.hasScore ? scoreRecord.gutScore.toString() : 'n/a';
    AppLogger.insights(
      'Rule-based Insights refreshed: meals=${meals.length}, symptoms=${symptoms.length}, patterns=${patterns.length}, score=$scoreText, forced=$force, elapsed=${stopwatch.elapsedMilliseconds}ms.',
    );
  }

  String _generationDayPreferenceKey(String uid) => 'last_rule_based_insight_generation_$uid';

  String _localDayKey(DateTime date) =>
      '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

  Future<void> _notifyForWeeklySummary(
    UserProfile? profile,
    WeeklyRecap recap,
    DateTime recapWeekStart,
    DateTime now,
  ) async {
    if (profile == null || profile.uid.trim().isEmpty) return;
    if (!profile.notifPrefs.enableAll || !profile.notifPrefs.weeklySummary) return;

    // A recap is useful once it contains at least one confirmed food event or
    // a scored day. Do not notify users about an empty placeholder recap.
    if ((recap.foodsLogged ?? 0) == 0 && recap.scoredDayCount == 0) return;

    final weekKey = _localDayKey(recapWeekStart);
    final notificationPreferenceKey = 'last_weekly_summary_notification_${profile.uid}';
    if (_prefs.getString(notificationPreferenceKey) == weekKey) return;
    final lastNotifiedAt = _prefs.getInt('last_weekly_summary_notification_at_${profile.uid}');
    if (lastNotifiedAt != null &&
        now.difference(DateTime.fromMillisecondsSinceEpoch(lastNotifiedAt)) < const Duration(days: 7)) {
      return;
    }

    try {
      await _insightRepository.saveHealthAlert(
        HealthAlert(
          id: '',
          title: AppStrings.notifWeeklySummaryTitle,
          message: AppStrings.notifWeeklySummaryBody,
          type: 'weekly_summary',
          createdAt: now,
          isRead: false,
        ),
      );
      await _notificationService.showWeeklySummaryNotification();
      await _prefs.setString(notificationPreferenceKey, weekKey);
      await _prefs.setInt('last_weekly_summary_notification_at_${profile.uid}', now.millisecondsSinceEpoch);
    } catch (error) {
      AppLogger.warning('Could not notify user about the weekly recap: $error');
    }
  }

  Future<void> _notifyForNewPatterns(
    UserProfile? profile,
    List<BodyPattern> previousPatterns,
    List<BodyPattern> currentPatterns,
    DateTime now,
  ) async {
    if (profile == null || !profile.notifPrefs.enableAll || !profile.notifPrefs.insightUpdates) return;

    String key(BodyPattern pattern) => pattern.id ?? '${pattern.type}|${pattern.trigger}|${pattern.reaction}';
    final known = previousPatterns.map(key).toSet();
    final hasNewPattern = currentPatterns.any((pattern) => !known.contains(key(pattern)));
    if (!hasNewPattern) return;

    final dayKey = '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    final notificationKey = 'last_rule_based_insight_notification_${profile.uid}';
    if (_prefs.getString(notificationKey) == dayKey) return;

    try {
      await _insightRepository.saveHealthAlert(
        HealthAlert(
          id: '',
          title: 'New pattern observation',
          message: 'Your recent logs show a repeated timing association. Review the observations and evidence in Insights.',
          type: 'insight_ready',
          createdAt: now,
          isRead: false,
        ),
      );
      await _notificationService.showInsightGeneratedNotification();
      await _prefs.setString(notificationKey, dayKey);
    } catch (error) {
      AppLogger.warning('Could not notify user about a new rule-based pattern: $error');
    }
  }
}
