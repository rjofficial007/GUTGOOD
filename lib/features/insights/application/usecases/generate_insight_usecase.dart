import 'package:gutgood/core/ai/protocol/ai_constants.dart';
import 'package:gutgood/core/models/models.dart';
import 'package:gutgood/core/services/gut_score_calculator_service.dart';
import 'package:gutgood/core/utils/logger_service.dart';
import 'package:gutgood/features/insights/data/services/pattern_engine_service.dart';
import 'package:gutgood/features/insights/domain/repositories/insight_repository.dart';
import 'package:gutgood/features/insights/domain/services/rule_based_insight_builder.dart';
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
  static const int initialInsightWindowDays = 14;

  /// The cooldown is local to the signed-in user and device. Keeping it in
  /// preferences avoids a Firestore read just to decide whether to refresh.
  bool hasGeneratedToday(String uid, {DateTime? at, bool personalized = true}) =>
      _prefs.getString(personalized ? _generationDayPreferenceKey(uid) : 'last_weekly_recap_generation_$uid') == _localDayKey(at ?? DateTime.now());

  Future<void> execute({bool force = false}) async {
    final stopwatch = Stopwatch()..start();
    final nowLocal = DateTime.now();
    final profile = await _authFirestoreService.getUserMetadata();
    if (profile?.insightsDisabled ?? false) {
      AppLogger.insights('Rule-based insight refresh skipped: Insights are disabled.');
      return;
    }

    final uid = profile?.uid.trim();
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
    final symptoms = fetchedSymptoms.where((symptom) => !symptom.createdAt.isAfter(nowLocal) && !symptom.eventTime.isAfter(nowLocal)).toList();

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
    final readinessSymptoms = symptoms
        .where(
          (symptom) =>
              !symptom.createdAt.isBefore(readinessStart) &&
              !symptom.eventTime.isBefore(readinessStart) &&
              symptom.symptom.trim().isNotEmpty &&
              symptom.symptom.toLowerCase() != 'unknown' &&
              symptom.provenance != RecordProvenance.keywordFallback,
        )
        .length;
    final personalizedReady = readinessMealCount >= minimumMealsForInitialInsight &&
        readinessSymptoms >= minimumSymptomsForInitialInsight;
    final generationPreferenceKey = uid == null || uid.isEmpty
        ? null
        : personalizedReady ? _generationDayPreferenceKey(uid) : 'last_weekly_recap_generation_$uid';
    if (generationPreferenceKey != null && _prefs.getString(generationPreferenceKey) == localDayKey) {
      AppLogger.insights('Refresh skipped: this refresh path already ran today.');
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

    // PatternEngineService uses structured symptoms only for meal-symptom
    // patterns. Reuse the fetched journal snapshot to avoid repeating history
    // reads. saveInsight writes the insight and pattern_data/latest in one batch,
    // so skip the engine's separate write.
    final patterns = personalizedReady
        ? await _patternEngineService.runAnalysis(mealData: meals, symptomData: symptoms, scanData: scans, persistResults: false)
        : <BodyPattern>[];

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
    if (!weekSymptoms.any((symptom) => symptom.provenance != RecordProvenance.keywordFallback &&
        symptom.symptom.trim().isNotEmpty && symptom.symptom.trim().toLowerCase() != 'unknown')) {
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

    final standaloneScans = standaloneScanRecords(meals: meals, scans: scans);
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

    final scoreText = scoreRecord.hasScore ? scoreRecord.gutScore.toString() : 'n/a';
    AppLogger.insights(
      'Rule-based Insights refreshed: meals=${meals.length}, symptoms=${symptoms.length}, patterns=${patterns.length}, score=$scoreText, forced=$force, elapsed=${stopwatch.elapsedMilliseconds}ms.',
    );
  }

  String _generationDayPreferenceKey(String uid) => 'last_rule_based_insight_generation_$uid';

  String _localDayKey(DateTime date) =>
      '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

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
