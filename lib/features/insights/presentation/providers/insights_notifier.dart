import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:gutgood/core/ai/client/ai_exceptions.dart';
import 'package:gutgood/core/models/models.dart';
import 'package:gutgood/core/services/app_state_service.dart';
import 'package:gutgood/core/utils/logger_service.dart';
import 'package:gutgood/core/utils/network_error_classifier.dart';
import 'package:gutgood/features/auth/domain/repositories/auth_repository.dart';
import 'package:gutgood/features/insights/application/usecases/generate_insight_ai_interpretation_usecase.dart';
import 'package:gutgood/features/insights/application/usecases/generate_insight_usecase.dart';
import 'package:gutgood/features/insights/application/usecases/get_better_food_swaps_usecase.dart';
import 'package:gutgood/features/insights/domain/models/food_pattern_summary.dart';
import 'package:gutgood/features/insights/domain/repositories/insight_repository.dart';
import 'package:gutgood/features/insights/domain/utils/insight_eligibility.dart';
import 'package:gutgood/features/insights/domain/utils/negative_food_evidence.dart';
import 'package:gutgood/features/insights/presentation/widgets/insights_pattern_style.dart';
import 'package:gutgood/infrastructure/firebase/analytics_service.dart';
import 'package:gutgood/infrastructure/firebase/firestore/gut_score_firestore_service.dart';
import 'package:rxdart/rxdart.dart';

@immutable
class BetterFoodSwapsState {
  const BetterFoodSwapsState({this.recommendations = const [], this.isLoading = false, this.quotaExceeded = false});

  final List<FoodSwap> recommendations;
  final bool isLoading;
  final bool quotaExceeded;
}

class InsightsNotifier with ChangeNotifier {
  InsightsNotifier(
    this._repository,
    this._appStateService,
    this._authRepository,
    this._analyticsService,
    this._generateInsightUseCase,
    this._generateInsightAiInterpretationUseCase, [
    this._gutScoreFirestoreService,
    this._getBetterFoodSwapsUseCase,
  ]) {
    _initDashboardStream();
    // Client-owned refresh: chat, manual journal, scanner, or profile writes
    // emit the existing data-change pulse; generation is debounced while the
    // client is active. The dashboard stream remains the rendering source.
    _appStateService.chatUpdated.addListener(_onDataUpdated);
    _appStateService.profileUpdated.addListener(_onProfileUpdated);
    _appStateService.sessionReset.addListener(_onSessionReset);

    // 🟢 Reactive Data Loading: Restart stream whenever auth state changes
    _authSub = _authRepository.authStateChanges.listen((user) {
      if (user != null) {
        if (_activeUid != null && _activeUid != user.uid) _onSessionReset(reloadCurrentUser: false);
        _activeUid = user.uid;
        _initDashboardStream();
      } else {
        _activeUid = null;
        _onSessionReset(reloadCurrentUser: false);
      }
    });
  }
  static const int initialMealLogTarget = GenerateInsightUseCase.minimumMealsForInitialInsight;
  static const int initialSymptomLogTarget = GenerateInsightUseCase.minimumSymptomsForInitialInsight;

  final InsightRepository _repository;
  final AppStateService _appStateService;
  final AuthRepository _authRepository;
  final AnalyticsService _analyticsService;
  final GenerateInsightUseCase _generateInsightUseCase;
  final GenerateInsightAiInterpretationUseCase _generateInsightAiInterpretationUseCase;
  final GutScoreFirestoreService? _gutScoreFirestoreService;
  final GetBetterFoodSwapsUseCase? _getBetterFoodSwapsUseCase;

  InsightsDashboardState _state = const InsightsDashboardState();
  GutScoreRecord? _latestScoreRecord;
  final ValueNotifier<BetterFoodSwapsState> _betterFoodSwapsState = ValueNotifier(const BetterFoodSwapsState());
  bool _isLoadingBetterFoodSwaps = false;
  String? _betterFoodSwapsRequestKey;
  int _betterFoodSwapsProfileRevision = 0;
  int _betterFoodSwapsLogRevision = 0;
  String? _betterFoodSwapsQuotaDate;

  GutScoreRecord? get latestScoreRecord => _latestScoreRecord;

  int _recentMeals = 0;
  bool _readinessCountsLoaded = false;
  String? _countsError;
  int _recentSymptoms = 0;
  FoodPatternSummary _foodPatternSummary = const FoodPatternSummary();

  int get recentMeals => _recentMeals;
  int get recentSymptoms => _recentSymptoms;
  FoodPatternSummary get foodPatternSummary => _foodPatternSummary;

  Future<void> _savePatternGenerationSkip(String stage, String reason) => _generateInsightUseCase.savePatternGenerationDebugReport(
    uid: _activeUid,
    report: PatternDiagnosticsReport.fromMap({
      'status': 'skipped',
      'stage': stage,
      'reason': reason,
      'recordedAt': DateTime.now().toIso8601String(),
      'readiness': {
        'mealCount': _recentMeals,
        'mealTarget': GenerateInsightUseCase.minimumMealsForInitialInsight,
        'eligibleSymptomCount': _recentSymptoms,
        'symptomTarget': GenerateInsightUseCase.minimumSymptomsForInitialInsight,
        'windowDays': GenerateInsightUseCase.initialInsightWindowDays,
        'personalizedReady': isSufficient,
      },
    }),
  );

  String? _loadError;
  String? _generationError;
  String? get errorMessage => _loadError ?? _countsError ?? _generationError;
  bool _disposed = false;
  int _sessionEpoch = 0;
  StreamSubscription<dynamic>? _authSub;
  String? _activeUid;

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  Future<void> retry() async {
    if (_isGenerating) {
      _generationRequestedWhileRunning = true;
      return;
    }
    if (_isLoading) return;
    _readinessCountsLoaded = false;
    _countsError = null;
    _initDashboardStream();
    await generateNewInsight(force: true);
  }

  bool _isLoading = false;
  bool _isGenerating = false;
  bool _generationRequestedWhileRunning = false;
  bool _bootstrapAttempted = false;
  bool _hasSeenDashboardState = false;
  Timer? _generationDebounce;
  Timer? _readinessCountsDebounce;
  StreamSubscription<InsightsDashboardState>? _dashboardSub;
  StreamSubscription<GutScoreRecord?>? _scoreSub;

  void _initDashboardStream() {
    final requestEpoch = _sessionEpoch;
    _dashboardSub?.cancel();
    _scoreSub?.cancel();
    _isLoading = true;
    _loadError = null;
    notifyListeners();

    _fetchReadinessCounts();
    _initScoreStream();

    _dashboardSub = _repository
        .getDashboardStateStream()
        .debounceTime(const Duration(milliseconds: 500))
        .listen(
          (newState) {
            if (requestEpoch != _sessionEpoch) return;
            final oldInsight = _state.latestInsight;
            final oldSwapKey = _betterFoodSwapsKey(oldInsight, patterns: _prioritizePatterns(_state.patterns));
            final newInsight = newState.latestInsight;
            final newSwapKey = _betterFoodSwapsKey(newInsight, patterns: _prioritizePatterns(newState.patterns));
            final hasNewJournalCounts = _hasSeenDashboardState && (newState.totalMeals != _state.totalMeals || newState.totalSymptoms != _state.totalSymptoms);
            _state = newState;
            if (oldSwapKey != newSwapKey) {
              _betterFoodSwapsRequestKey = null;
              _isLoadingBetterFoodSwaps = false;
              if (_betterFoodSwapsState.value.isLoading) {
                _betterFoodSwapsState.value = BetterFoodSwapsState(recommendations: _betterFoodSwapsState.value.recommendations);
              }
            }
            _hasSeenDashboardState = true;
            _loadError = null;
            if (hasNewJournalCounts) _scheduleGeneration();

            // Release-gated single-line state summary (replaces the old debugPrint
            // dump, which also ran in production builds).
            AppLogger.debug(
              'Insights state: meals=${_state.totalMeals} symptoms=${_state.totalSymptoms} '
              'scans=${_state.totalScans} patterns=${_state.patterns.length} '
              'alerts=${_state.alerts.length} sufficient=$isSufficient',
            );

            _appStateService.setInsightsData(_state.latestInsight);

            // Bootstrap the daily snapshot when the recent meal and symptom
            // thresholds are met. The count loader also schedules
            // generation when it finishes, so this is safe during loading.
            if (_state.latestInsight == null && !_isGenerating && !_bootstrapAttempted) {
              _bootstrapAttempted = true;
              generateNewInsight();
            }

            if (oldInsight != _state.latestInsight) {}

            _isLoading = false;
            notifyListeners();
          },
          onError: (e) {
            if (requestEpoch != _sessionEpoch) return;
            AppLogger.error('InsightsNotifier: Stream error', error: e);
            _loadError = 'Could not load insights';
            _isLoading = false;
            notifyListeners();
          },
        );
  }

  void _initScoreStream() {
    final requestEpoch = _sessionEpoch;
    _scoreSub?.cancel();
    final scoreService = _gutScoreFirestoreService;
    if (scoreService != null) {
      _scoreSub = scoreService.watchLatestGutScore().listen(
        (record) {
          if (requestEpoch != _sessionEpoch) return;
          _latestScoreRecord = record;
          notifyListeners();
        },
        onError: (e) {
          if (requestEpoch != _sessionEpoch) return;
          AppLogger.error('InsightsNotifier: Score stream error', error: e);
        },
      );
    }
  }

  AIInsight? get latestInsight => _state.latestInsight;

  Future<PatternDetailExplanation?> generatePatternDetailExplanation(AIInsight insight, BodyPattern pattern) async {
    try {
      if (_activeUid != null && insight.uid != _activeUid) return null;
      return await _generateInsightAiInterpretationUseCase.executeForPattern(insight, pattern);
    } catch (error) {
      if (error is AiQuotaExceededException) rethrow;
      AppLogger.insights('Could not prepare the AI pattern explanation; the saved observation remains available.');
      return null;
    }
  }

  Future<PatternDetailExplanation?> generateFoodPatternExplanation(AIInsight insight, FoodPatternSummary foodPattern) async {
    try {
      if (_activeUid != null && insight.uid != _activeUid) return null;
      return await _generateInsightAiInterpretationUseCase.executeForFoodPattern(insight, foodPattern);
    } catch (error) {
      if (error is AiQuotaExceededException) rethrow;
      AppLogger.insights('Could not prepare the AI food pattern explanation.');
      return null;
    }
  }

  ValueListenable<BetterFoodSwapsState> get betterFoodSwapsListenable => _betterFoodSwapsState;
  List<FoodSwap> get betterFoodSwaps => _betterFoodSwapsState.value.recommendations;
  bool get isLoadingBetterFoodSwaps => _isLoadingBetterFoodSwaps;
  bool get shouldGetBetterFoodSwaps {
    final insight = latestInsight;
    final quotaCanRetryToday = _betterFoodSwapsState.value.quotaExceeded && _betterFoodSwapsQuotaDate != _localDateKey();
    final hasLoggedFood = _recentMeals > 0;
    final hasSavedSwaps = insight?.foodSwaps.isNotEmpty == true;
    return _readinessCountsLoaded &&
        (hasLoggedFood || hasSavedSwaps) &&
        _getBetterFoodSwapsUseCase != null &&
        !_isLoadingBetterFoodSwaps &&
        (_betterFoodSwapsRequestKey != _betterFoodSwapsKey(insight) || quotaCanRetryToday);
  }

  Future<void> getBetterFoodSwaps() async {
    final insight = latestInsight;
    final useCase = _getBetterFoodSwapsUseCase;
    if (useCase == null || !shouldGetBetterFoodSwaps) return;

    final requestKey = _betterFoodSwapsKey(insight);
    final requestEpoch = _sessionEpoch;
    _betterFoodSwapsRequestKey = requestKey;
    _isLoadingBetterFoodSwaps = true;
    _betterFoodSwapsState.value = BetterFoodSwapsState(recommendations: _betterFoodSwapsState.value.recommendations, isLoading: true);
    List<FoodSwap>? generatedSwaps;
    var quotaExceeded = false;
    try {
      final swaps = await useCase.execute(insight, patterns: prioritizedPatterns);
      generatedSwaps = List.unmodifiable(swaps);
    } catch (error, stackTrace) {
      quotaExceeded = error is AiQuotaExceededException;
      if (error is BetterFoodSwapsQuotaExceededException) {
        generatedSwaps = error.partialRecommendations;
      }
      if (quotaExceeded) _betterFoodSwapsQuotaDate = _localDateKey();
      if (quotaExceeded) {
        AppLogger.info('Better food swaps paused because the daily AI limit was reached.');
      } else if (isOfflineError(error)) {
        AppLogger.network('Better food swaps offline for insight');
      } else {
        AppLogger.ai('Insights: Could not load better food swaps', error: error, stackTrace: stackTrace);
      }
    } finally {
      _isLoadingBetterFoodSwaps = false;
      final current = _betterFoodSwapsState.value;
      if (_isCurrentBetterFoodSwapRequest(requestEpoch, requestKey)) {
        final recommendations = generatedSwaps ?? (quotaExceeded ? const <FoodSwap>[] : current.recommendations);
        _betterFoodSwapsState.value = BetterFoodSwapsState(recommendations: recommendations, quotaExceeded: quotaExceeded, isLoading: false);
      } else {
        _betterFoodSwapsState.value = BetterFoodSwapsState(recommendations: current.recommendations, quotaExceeded: current.quotaExceeded, isLoading: false);
      }
    }
  }

  String _betterFoodSwapsKey(AIInsight? insight, {Iterable<BodyPattern>? patterns}) {
    final signals = NegativeFoodEvidence.collect(insight, additionalPatterns: patterns ?? prioritizedPatterns).entries.toList()..sort((a, b) => a.key.compareTo(b.key));
    final evidence = [
      for (final entry in signals) [entry.key, entry.value.sourceName, entry.value.context, entry.value.occurrenceCount, entry.value.imageUrl],
    ];
    final savedSwaps = [
      for (final swap in insight?.foodSwaps ?? const <FoodSwap>[])
        [
          swap.source.name,
          for (final alternative in swap.alternatives) [alternative.name, alternative.reason, alternative.whyBetterOption],
        ],
    ];

    // updatedAt changes on ordinary snapshot refreshes, even when swap inputs
    // are unchanged. Key on the evidence that actually drives swap generation.
    return jsonEncode({
      'uid': insight?.uid ?? _activeUid ?? '',
      'insightId': insight?.firestoreId ?? insight?.id?.toString() ?? '',
      'evidence': evidence,
      'savedSwaps': savedSwaps,
      'loggedFoodCount': _recentMeals,
      'logRevision': _betterFoodSwapsLogRevision,
      'profileRevision': _betterFoodSwapsProfileRevision,
    });
  }

  String _localDateKey() {
    final now = DateTime.now();
    final month = now.month.toString().padLeft(2, '0');
    final day = now.day.toString().padLeft(2, '0');
    return '${now.year}-$month-$day';
  }

  bool _isCurrentBetterFoodSwapRequest(int requestEpoch, String requestKey) =>
      !_disposed && requestEpoch == _sessionEpoch && _betterFoodSwapsRequestKey == requestKey && _betterFoodSwapsKey(latestInsight) == requestKey;

  List<AIInsight> get insightHistory => const [];

  /// Returns up to five observations prioritized by repeated log count and recency.
  /// 🟢 NEW: Deduplicates patterns by trigger and type before returning.
  List<BodyPattern> get prioritizedPatterns => _prioritizePatterns(_state.patterns);

  List<BodyPattern> _prioritizePatterns(Iterable<BodyPattern> patterns) {
    final categoryMap = <String, List<BodyPattern>>{};

    for (final p in patterns) {
      final categoryKey = p.type.trim().toLowerCase();
      categoryMap.putIfAbsent(categoryKey, () => []).add(p);
    }

    final consolidated = <BodyPattern>[];

    for (final entry in categoryMap.entries) {
      final categoryPatterns = entry.value;
      if (categoryPatterns.isEmpty) continue;

      if (categoryPatterns.length == 1) {
        consolidated.add(categoryPatterns.first);
        continue;
      }

      categoryPatterns.sort((a, b) {
        final aTrigger = a.trigger.trim();
        final bTrigger = b.trigger.trim();
        final aHigh = _isHighImpactTrigger(aTrigger);
        final bHigh = _isHighImpactTrigger(bTrigger);
        if (aHigh != bHigh) return aHigh ? -1 : 1;
        if (a.frequency != b.frequency) return b.frequency.compareTo(a.frequency);
        return b.updatedAt.compareTo(a.updatedAt);
      });

      final primary = categoryPatterns.first;
      final totalFreq = categoryPatterns.fold<int>(0, (sum, p) => sum + p.frequency);

      final foodBreakdowns = categoryPatterns
          .where((p) => p.trigger.trim().isNotEmpty && p.frequency > 0)
          .map((p) => '${p.trigger.trim()} (${p.frequency} ${p.frequency == 1 ? 'log' : 'logs'})')
          .take(2)
          .toList();

      final categoryName = insightPatternCategoryTitle(primary.type) ?? primary.reaction;
      final desc = foodBreakdowns.isNotEmpty ? '$categoryName observed after ${foodBreakdowns.join(' and ')}.' : primary.description;

      final allFoods = <String>{};
      for (final p in categoryPatterns) {
        for (final food in p.involvedFoods) {
          final f = food.trim();
          if (f.isNotEmpty && !f.contains('+') && !f.contains(',')) allFoods.add(f);
        }
        final t = p.trigger.trim();
        if (t.isNotEmpty && !t.contains('+') && !t.contains(',')) allFoods.add(t);
      }

      final sortedFoods = _prioritizeTriggers(allFoods);
      final mergedOccurrences = categoryPatterns.expand((p) => p.occurrences).toList()..sort((a, b) => b.date.compareTo(a.date));

      consolidated.add(
        BodyPattern(
          id: primary.id,
          type: primary.type,
          trigger: sortedFoods.firstOrNull ?? primary.trigger,
          reaction: primary.reaction,
          frequency: totalFreq,
          confidence: primary.confidence,
          confidenceScore: primary.confidenceScore,
          description: desc,
          involvedFoods: sortedFoods,
          relatedFoodIds: primary.relatedFoodIds,
          recommendation: primary.recommendation,
          updatedAt: primary.updatedAt,
          occurrences: mergedOccurrences,
          commonFactors: primary.commonFactors,
          totalSimilarMeals: primary.totalSimilarMeals,
          timeframeDays: primary.timeframeDays,
          typicalTiming: primary.typicalTiming,
          typicalDelay: primary.typicalDelay,
          impactDirection: primary.impactDirection,
          impactLevel: primary.impactLevel,
          evidenceRatio: primary.evidenceRatio,
          positiveCount: primary.positiveCount,
          negativeCount: primary.negativeCount,
        ),
      );
    }

    consolidated.sort((a, b) => b.frequency.compareTo(a.frequency));
    return consolidated;
  }

  static bool _isHighImpactTrigger(String food) {
    final l = food.toLowerCase();
    return l.contains('fries') ||
        l.contains('shake') ||
        l.contains('churros') ||
        l.contains('pizza') ||
        l.contains('soda') ||
        l.contains('donut') ||
        l.contains('espresso') ||
        l.contains('wine') ||
        l.contains('chocolate') ||
        l.contains('sugar') ||
        l.contains('spicy') ||
        l.contains('tacos') ||
        l.contains('pasta') ||
        l.contains('fried') ||
        l.contains('burger') ||
        l.contains('bread') ||
        l.contains('toast');
  }

  static List<String> _prioritizeTriggers(Iterable<String> foods) =>
      foods.where((f) => f.trim().isNotEmpty && !f.contains('+') && !f.contains(',')).map((f) => f.trim()).toSet().toList()..sort((a, b) {
        final aImpact = _isHighImpactTrigger(a) ? 0 : 1;
        final bImpact = _isHighImpactTrigger(b) ? 0 : 1;
        if (aImpact != bImpact) return aImpact.compareTo(bImpact);
        return a.compareTo(b);
      });

  List<HealthAlert> get healthAlerts => _state.alerts;

  Future<void> _fetchReadinessCounts() async {
    final requestEpoch = _sessionEpoch;
    try {
      final previousMeals = _recentMeals;
      final previousSymptoms = _recentSymptoms;
      final hadReadinessCounts = _readinessCountsLoaded;
      final now = DateTime.now();
      final readinessStart = now.subtract(const Duration(days: GenerateInsightUseCase.initialInsightWindowDays));
      final allHistoryStart = DateTime.fromMillisecondsSinceEpoch(0);
      final results = await Future.wait([_repository.getRecentMeals(allHistoryStart), _repository.getRecentSymptoms(readinessStart), _repository.getRecentScans(allHistoryStart)]);
      if (requestEpoch != _sessionEpoch) return;
      final allMealLogs = (results[0] as List<MealLog>).where((meal) => !meal.createdAt.isAfter(now) && !meal.eventTime.isAfter(now)).toList();
      final allScans = (results[2] as List<ScanResult>).where((scan) => !scan.createdAt.isAfter(now)).toList();
      final recentMealLogs = allMealLogs.where((meal) => !meal.createdAt.isBefore(readinessStart) && !meal.eventTime.isBefore(readinessStart)).toList();
      final recentScans = allScans.where((scan) => !scan.createdAt.isBefore(readinessStart)).toList();
      final confirmedMeals = confirmedFoodMeals(meals: recentMealLogs, scans: recentScans);
      final confirmedScanOnlyMeals = standaloneScanRecords(meals: recentMealLogs, scans: recentScans).where((scan) => !scan.createdAt.isBefore(readinessStart)).length;
      _foodPatternSummary = FoodPatternSummary.fromLogs(meals: allMealLogs, scans: allScans, now: now);
      _recentMeals = confirmedMeals.length + confirmedScanOnlyMeals;
      _recentSymptoms = (results[1] as List<SymptomLog>)
          .where((symptom) => !symptom.createdAt.isAfter(now) && !symptom.eventTime.isAfter(now) && !symptom.eventTime.isBefore(readinessStart) && isEligibleInsightSymptom(symptom))
          .length;
      _countsError = null;
      _readinessCountsLoaded = true;
      if (previousMeals != _recentMeals) {
        _betterFoodSwapsLogRevision++;
        if (_isLoadingBetterFoodSwaps) {
          _betterFoodSwapsRequestKey = null;
          _isLoadingBetterFoodSwaps = false;
          if (_betterFoodSwapsState.value.isLoading) {
            _betterFoodSwapsState.value = BetterFoodSwapsState(recommendations: _betterFoodSwapsState.value.recommendations);
          }
        }
      }
      if (!hadReadinessCounts || previousMeals != _recentMeals || previousSymptoms != _recentSymptoms) {
        _scheduleGeneration();
      }
      notifyListeners();
    } catch (e) {
      if (requestEpoch != _sessionEpoch) return;
      _countsError = 'Could not load recent log counts';
      _foodPatternSummary = const FoodPatternSummary();
      _readinessCountsLoaded = true;
      if (isOfflineError(e)) {
        AppLogger.network('InsightsNotifier: Fetching readiness counts offline; keeping local state');
      } else {
        AppLogger.error('InsightsNotifier: Failed to fetch recent readiness counts', error: e);
      }
      notifyListeners();
    }
  }

  int get totalMeals => _state.totalMeals;
  int get totalSymptoms => _state.totalSymptoms;
  int get totalScans => _state.totalScans;

  /// Only journaled meals count toward personal food-learning progress;
  /// informational scans remain visible in scan history but are not meals.
  int get totalFoodScans => _state.totalMeals;

  /// A confirmed meal starts the food baseline. Symptoms are optional context
  /// for patterns and never gate food insights.
  bool get isSufficient => recentMeals > 0;

  bool get isLoading => _isLoading || !_readinessCountsLoaded;
  bool get isGenerating => _isGenerating;
  Future<void> markAllAlertsAsRead() async {
    final unreadIds = _state.alerts.where((a) => !a.isRead).map((a) => a.id).toList();
    if (unreadIds.isEmpty) return;

    // Local optimistic update
    final updatedAlerts = _state.alerts.map((a) => unreadIds.contains(a.id) ? a.copyWith(isRead: true) : a).toList();
    _state = _state.copyWith(alerts: updatedAlerts);
    notifyListeners();

    try {
      await _repository.markAlertsAsRead(unreadIds);
    } catch (e) {
      AppLogger.error('InsightsNotifier: Error marking alerts as read', error: e);
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _authSub?.cancel();
    _generationDebounce?.cancel();
    _readinessCountsDebounce?.cancel();
    _dashboardSub?.cancel();
    _scoreSub?.cancel();
    _betterFoodSwapsState.dispose();
    _appStateService.chatUpdated.removeListener(_onDataUpdated);
    _appStateService.profileUpdated.removeListener(_onProfileUpdated);
    _appStateService.sessionReset.removeListener(_onSessionReset);
    super.dispose();
  }

  /// Runs the on-device deterministic pipeline after journal/profile updates,
  /// dashboard-counter changes, initial bootstrap, or manual refresh.
  Future<void> generateNewInsight({bool force = false}) async {
    if (_isGenerating) {
      _generationRequestedWhileRunning = true;
      return;
    }
    if (!_readinessCountsLoaded) {
      AppLogger.insights(
        'Rule-based insight refresh deferred: recentMeals=$recentMeals/${GenerateInsightUseCase.minimumMealsForInitialInsight}, '
        'recentSymptoms=$recentSymptoms/${GenerateInsightUseCase.minimumSymptomsForInitialInsight}, '
        'windowDays=${GenerateInsightUseCase.initialInsightWindowDays}.',
      );
      await _savePatternGenerationSkip('readiness_counts', 'Recent meal and symptom counts have not finished loading; generation was deferred.');
      return;
    }
    final activeUid = _activeUid;
    _generationDebounce?.cancel();
    _isGenerating = true;
    final requestEpoch = _sessionEpoch;
    _generationError = null;
    notifyListeners();

    AppLogger.insights('InsightsNotifier: generation started');
    try {
      await _analyticsService.logEvent(name: 'insight_generation_requested');
      await _generateInsightUseCase.execute(force: force);
      AppLogger.insights('InsightsNotifier: generation successful');
    } catch (e) {
      if (requestEpoch == _sessionEpoch) _generationError = 'Could not refresh insights';
      await _generateInsightUseCase.savePatternGenerationDebugReport(
        uid: activeUid,
        report: PatternDiagnosticsReport.fromMap({
          'status': 'failed',
          'stage': 'generation_error',
          'reason': 'Pattern generation or Insight refresh stopped with an error: $e',
          'recordedAt': DateTime.now().toIso8601String(),
          'readiness': {
            'mealCount': _recentMeals,
            'mealTarget': GenerateInsightUseCase.minimumMealsForInitialInsight,
            'eligibleSymptomCount': _recentSymptoms,
            'symptomTarget': GenerateInsightUseCase.minimumSymptomsForInitialInsight,
            'windowDays': GenerateInsightUseCase.initialInsightWindowDays,
            'personalizedReady': isSufficient,
          },
        }),
      );
      // Background-only generation: the UI keeps showing the cached
      // dashboard. Classify so offline failures read as offline in logs.
      if (isOfflineError(e)) {
        AppLogger.insights('InsightsNotifier: generation skipped (offline); cached dashboard kept');
      } else if (e is AiQuotaExceededException) {
        AppLogger.insights('InsightsNotifier: generation skipped (quota exceeded)');
      } else {
        AppLogger.error('InsightsNotifier: generation failed', error: e);
      }
    } finally {
      if (requestEpoch == _sessionEpoch) {
        _isGenerating = false;
        notifyListeners();
        if (_generationRequestedWhileRunning) {
          _generationRequestedWhileRunning = false;
          _scheduleGeneration();
        }
      }
    }
  }

  void _onDataUpdated() {
    _betterFoodSwapsRequestKey = null;
    _betterFoodSwapsLogRevision++;
    _readinessCountsDebounce?.cancel();
    _readinessCountsDebounce = Timer(const Duration(milliseconds: 300), () {
      if (!_disposed) {
        _fetchReadinessCounts();
        if (shouldGetBetterFoodSwaps) {
          getBetterFoodSwaps();
        }
      }
    });
  }

  void _onProfileUpdated() {
    _betterFoodSwapsProfileRevision++;
    _betterFoodSwapsRequestKey = null;
    _betterFoodSwapsQuotaDate = null;
    _isLoadingBetterFoodSwaps = false;
    _betterFoodSwapsState.value = const BetterFoodSwapsState();
    _onDataUpdated();
    notifyListeners();
  }

  void _scheduleGeneration() {
    if (!_readinessCountsLoaded) return;
    _generationDebounce?.cancel();
    _generationDebounce = Timer(const Duration(seconds: 1), () {
      generateNewInsight().catchError((e, st) {
        if (e is AiQuotaExceededException) {
          AppLogger.insights('InsightsNotifier: background generation skipped (quota exceeded)');
        } else if (!isOfflineError(e)) {
          AppLogger.error('InsightsNotifier: background generation failed', error: e, stackTrace: st);
        }
      });
    });
  }

  void _onSessionReset({bool reloadCurrentUser = true}) {
    _sessionEpoch++;
    _generationDebounce?.cancel();
    _readinessCountsDebounce?.cancel();
    _bootstrapAttempted = false;
    _generationRequestedWhileRunning = false;
    _hasSeenDashboardState = false;
    _recentMeals = 0;
    _readinessCountsLoaded = false;
    _countsError = null;
    _recentSymptoms = 0;
    _foodPatternSummary = const FoodPatternSummary();
    _loadError = null;
    _generationError = null;
    _isLoading = false;
    _isGenerating = false;
    _state = const InsightsDashboardState();
    _latestScoreRecord = null;
    _betterFoodSwapsState.value = const BetterFoodSwapsState();
    _isLoadingBetterFoodSwaps = false;
    _betterFoodSwapsRequestKey = null;
    _betterFoodSwapsProfileRevision = 0;
    _betterFoodSwapsLogRevision = 0;
    _betterFoodSwapsQuotaDate = null;
    _dashboardSub?.cancel();
    _scoreSub?.cancel();
    notifyListeners();

    final currentUser = _authRepository.currentUser;
    if (reloadCurrentUser && currentUser != null && !_appStateService.isLoggingOut.value) {
      _activeUid = currentUser.uid;
      _initDashboardStream();
    } else if (currentUser == null || _appStateService.isLoggingOut.value) {
      _activeUid = null;
    }
  }
}
