import 'dart:async';

import 'package:flutter/material.dart';
import 'package:gutgood/core/ai/client/ai_exceptions.dart';
import 'package:gutgood/core/models/models.dart';
import 'package:gutgood/core/services/app_state_service.dart';
import 'package:gutgood/core/utils/logger_service.dart';
import 'package:gutgood/core/utils/network_error_classifier.dart';
import 'package:gutgood/features/auth/domain/repositories/auth_repository.dart';
import 'package:gutgood/features/insights/application/usecases/generate_insight_ai_interpretation_usecase.dart';
import 'package:gutgood/features/insights/application/usecases/generate_insight_usecase.dart';
import 'package:gutgood/features/insights/application/usecases/get_better_food_swaps_usecase.dart';
import 'package:gutgood/features/insights/domain/repositories/insight_repository.dart';
import 'package:gutgood/features/insights/domain/utils/insight_eligibility.dart';
import 'package:gutgood/infrastructure/firebase/analytics_service.dart';
import 'package:gutgood/infrastructure/firebase/firestore/gut_score_firestore_service.dart';
import 'package:rxdart/rxdart.dart';

part '../../old_insight/presentation/providers/legacy_insights_notifier.dart';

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
    _appStateService.profileUpdated.addListener(_onDataUpdated);
    _appStateService.sessionReset.addListener(_onSessionReset);

    // 🟢 Reactive Data Loading: Restart stream whenever auth state changes
    _authSub = _authRepository.authStateChanges.listen((user) {
      if (user != null) {
        if (_activeUid != null && _activeUid != user.uid) _onSessionReset();
        _activeUid = user.uid;
        _initDashboardStream();
      } else {
        _activeUid = null;
        _onSessionReset();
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
  List<AIInsight> _insightHistory = [];
  // Backing state used only by the legacy notifier extension in old_insight/.
  GutExperiment? _activeExperiment;
  GutScoreRecord? _latestScoreRecord;
  List<FoodSwap> _betterFoodSwaps = const [];
  bool _isLoadingBetterFoodSwaps = false;
  String? _betterFoodSwapsRequestKey;

  GutScoreRecord? get latestScoreRecord => _latestScoreRecord;

  int _recentMeals = 0;
  bool _readinessCountsLoaded = false;
  String? _countsError;
  int _recentSymptoms = 0;

  int get recentMeals => _recentMeals;
  int get recentSymptoms => _recentSymptoms;

  Future<void> _savePatternGenerationSkip(String stage, String reason) =>
      _generateInsightUseCase.savePatternGenerationDebugReport(
        uid: _activeUid,
        report: {
          'status': 'skipped',
          'stage': stage,
          'reason': reason,
          'attemptedAt': DateTime.now().toIso8601String(),
          'readiness': {
            'mealCount': _recentMeals,
            'mealTarget': GenerateInsightUseCase.minimumMealsForInitialInsight,
            'eligibleSymptomCount': _recentSymptoms,
            'symptomTarget': GenerateInsightUseCase.minimumSymptomsForInitialInsight,
            'windowDays': GenerateInsightUseCase.initialInsightWindowDays,
            'personalizedReady': isSufficient,
          },
        },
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
    if (_isLoading || _isGenerating) return;
    _readinessCountsLoaded = false;
    _countsError = null;
    _initDashboardStream();
    await generateNewInsight(force: true);
  }

  bool _isLoading = false;
  bool _isGenerating = false;
  bool _isGeneratingAiInterpretation = false;
  String? _aiInterpretationError;
  InsightAiInterpretation? _lastAiInterpretation;
  String? _lastAiInterpretationUid;
  bool _bootstrapAttempted = false;
  bool _hasSeenDashboardState = false;
  Timer? _generationDebounce;
  Timer? _readinessCountsDebounce;
  Timer? _interpretationDayReset;
  StreamSubscription<InsightsDashboardState>? _dashboardSub;
  StreamSubscription<GutExperiment?>? _experimentSub;
  StreamSubscription<GutScoreRecord?>? _scoreSub;

  void _initDashboardStream() {
    final requestEpoch = _sessionEpoch;
    _dashboardSub?.cancel();
    _scoreSub?.cancel();
    _isLoading = true;
    _loadError = null;
    notifyListeners();

    _fetchHistory();
    _fetchReadinessCounts();
    _initScoreStream();

    _dashboardSub = _repository
        .getDashboardStateStream()
        .debounceTime(const Duration(milliseconds: 500))
        .listen(
          (newState) {
            if (requestEpoch != _sessionEpoch) return;
            final oldInsight = _state.latestInsight;
            final hasNewJournalCounts =
                _hasSeenDashboardState && (newState.totalMeals != _state.totalMeals || newState.totalSymptoms != _state.totalSymptoms || newState.totalScans != _state.totalScans);
            _state = newState;
            if (oldInsight != newState.latestInsight) {
              _betterFoodSwaps = const [];
              _isLoadingBetterFoodSwaps = false;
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

            if (oldInsight != _state.latestInsight) {
              _fetchHistory();
            }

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

  Future<void> _fetchHistory() async {
    final requestEpoch = _sessionEpoch;
    try {
      final history = await _repository.getInsightHistory();
      if (requestEpoch != _sessionEpoch) return;
      await _analyticsService.logEvent(name: 'insight_history_viewed', parameters: {'count': history.length});
      if (requestEpoch != _sessionEpoch) return;
      _insightHistory = history;

      // If we have history but no stream data yet, notify so UI can show the latest cached insight
      notifyListeners();
    } catch (e) {
      AppLogger.error('InsightsNotifier: Failed to fetch history', error: e);
    }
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

  AIInsight? get latestInsight => _state.latestInsight ?? (_insightHistory.isNotEmpty ? _insightHistory.first : null);
  List<FoodSwap> get betterFoodSwaps => _betterFoodSwaps;
  bool get isLoadingBetterFoodSwaps => _isLoadingBetterFoodSwaps;
  bool get shouldGetBetterFoodSwaps {
    final insight = latestInsight;
    return insight != null &&
        _getBetterFoodSwapsUseCase != null &&
        !_isLoadingBetterFoodSwaps &&
        _betterFoodSwapsRequestKey != _betterFoodSwapsKey(insight);
  }

  Future<void> getBetterFoodSwaps() async {
    final insight = latestInsight;
    final useCase = _getBetterFoodSwapsUseCase;
    if (insight == null || useCase == null || !shouldGetBetterFoodSwaps) return;

    final requestKey = _betterFoodSwapsKey(insight);
    final requestEpoch = _sessionEpoch;
    _betterFoodSwapsRequestKey = requestKey;
    _betterFoodSwaps = const [];
    _isLoadingBetterFoodSwaps = true;
    notifyListeners();
    try {
      final swaps = await useCase.execute(
        insight,
        patterns: prioritizedPatterns,
      );
      if (!_isCurrentBetterFoodSwapRequest(requestEpoch, requestKey)) return;
      _betterFoodSwaps = swaps;
    } catch (error, stackTrace) {
      if (!_isCurrentBetterFoodSwapRequest(requestEpoch, requestKey)) return;
      AppLogger.ai(
        'Insights: Could not load better food swaps',
        error: error,
        stackTrace: stackTrace,
      );
    } finally {
      if (_isCurrentBetterFoodSwapRequest(requestEpoch, requestKey)) {
        _isLoadingBetterFoodSwaps = false;
        notifyListeners();
      }
    }
  }

  String _betterFoodSwapsKey(AIInsight insight) =>
      '${insight.uid ?? ''}:${insight.firestoreId ?? insight.id ?? ''}:${insight.updatedAt.toIso8601String()}';

  bool _isCurrentBetterFoodSwapRequest(int requestEpoch, String requestKey) =>
      requestEpoch == _sessionEpoch &&
      _betterFoodSwapsRequestKey == requestKey &&
      latestInsight != null &&
      _betterFoodSwapsKey(latestInsight!) == requestKey;

  List<AIInsight> get insightHistory => _insightHistory.where((insight) => insight.status == AIInsight.statusReady).toList();
  /// Returns up to five observations prioritized by repeated log count and recency.
  /// 🟢 NEW: Deduplicates patterns by trigger and type before returning.
  List<BodyPattern> get prioritizedPatterns {
    final seenKeys = <String>{};
    final uniquePatterns = <BodyPattern>[];

    final sorted = [..._state.patterns]
      ..sort((a, b) {
        if (a.frequency != b.frequency) return b.frequency.compareTo(a.frequency);
        return b.updatedAt.compareTo(a.updatedAt);
      });

    for (final p in sorted) {
      final key = '${p.type}_${p.trigger.toLowerCase().trim()}';
      if (seenKeys.add(key)) {
        uniquePatterns.add(p);
      }
    }

    return uniquePatterns.take(5).toList();
  }

  List<HealthAlert> get healthAlerts => _state.alerts;

  Future<void> _fetchReadinessCounts() async {
    final requestEpoch = _sessionEpoch;
    try {
      final now = DateTime.now();
      final readinessStart = now.subtract(const Duration(days: GenerateInsightUseCase.initialInsightWindowDays));
      final results = await Future.wait([
        _repository.getRecentMeals(readinessStart),
        _repository.getRecentSymptoms(readinessStart),
        _repository.getRecentScans(readinessStart),
      ]);
      if (requestEpoch != _sessionEpoch) return;
      final recentMealLogs = (results[0] as List<MealLog>)
          .where((meal) => !meal.createdAt.isAfter(now) && !meal.eventTime.isAfter(now) && !meal.eventTime.isBefore(readinessStart))
          .toList();
      final recentScans = (results[2] as List<ScanResult>).where((scan) => !scan.createdAt.isAfter(now)).toList();
      final confirmedMeals = confirmedFoodMeals(meals: recentMealLogs, scans: recentScans);
      final confirmedScanOnlyMeals = standaloneScanRecords(meals: recentMealLogs, scans: recentScans)
          .where((scan) => !scan.createdAt.isBefore(readinessStart))
          .length;
      _recentMeals = confirmedMeals.length + confirmedScanOnlyMeals;
      _recentSymptoms = (results[1] as List<SymptomLog>)
          .where((symptom) =>
              !symptom.createdAt.isAfter(now) &&
              !symptom.eventTime.isAfter(now) &&
              !symptom.eventTime.isBefore(readinessStart) &&
              isEligibleInsightSymptom(symptom))
          .length;
      _countsError = null;
      _readinessCountsLoaded = true;
      _scheduleGeneration();
      notifyListeners();
    } catch (e) {
      if (requestEpoch != _sessionEpoch) return;
      _countsError = 'Could not load recent log counts';
      _readinessCountsLoaded = true;
      AppLogger.error('InsightsNotifier: Failed to fetch recent readiness counts', error: e);
      notifyListeners();
    }
  }

  int get totalMeals => _state.totalMeals;
  int get totalSymptoms => _state.totalSymptoms;
  int get totalScans => _state.totalScans;

  /// Only journaled meals count toward personal food-learning progress;
  /// informational scans remain visible in scan history but are not meals.
  int get totalFoodScans => _state.totalMeals;

  /// Initial readiness needs recent confirmed meals plus a user-reported
  /// symptom. The generated snapshot still refreshes at most once per day.
  bool get isSufficient =>
      recentMeals >= GenerateInsightUseCase.minimumMealsForInitialInsight &&
      recentSymptoms >= GenerateInsightUseCase.minimumSymptomsForInitialInsight;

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
    _interpretationDayReset?.cancel();
    _interpretationDayReset = null;
    _dashboardSub?.cancel();
    _experimentSub?.cancel();
    _scoreSub?.cancel();
    _appStateService.chatUpdated.removeListener(_onDataUpdated);
    _appStateService.profileUpdated.removeListener(_onDataUpdated);
    _appStateService.sessionReset.removeListener(_onSessionReset);
    super.dispose();
  }

  /// Runs the on-device deterministic pipeline. Called after journal/profile
  /// updates, dashboard-counter changes, screen bootstrap, and manual refresh.
  Future<void> generateNewInsight({bool force = false}) async {
    if (_isGenerating) return;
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
    if (activeUid != null && _generateInsightUseCase.hasGeneratedToday(activeUid, personalized: isSufficient)) {
      AppLogger.insights('Rule-based insight refresh skipped: already generated for the local day.');
      await _savePatternGenerationSkip('daily_refresh_guard', 'The local daily refresh limit has already been reached. New pattern detection did not run.');
      return;
    }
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
        report: {
          'status': 'failed',
          'stage': 'generation_error',
          'reason': 'Pattern generation or Insight refresh stopped with an error: $e',
          'attemptedAt': DateTime.now().toIso8601String(),
          'readiness': {
            'mealCount': _recentMeals,
            'mealTarget': GenerateInsightUseCase.minimumMealsForInitialInsight,
            'eligibleSymptomCount': _recentSymptoms,
            'symptomTarget': GenerateInsightUseCase.minimumSymptomsForInitialInsight,
            'windowDays': GenerateInsightUseCase.initialInsightWindowDays,
            'personalizedReady': isSufficient,
          },
        },
      );
      // Background-only generation: the UI keeps showing the cached
      // dashboard. Classify so offline failures read as offline in logs.
      if (isOfflineError(e)) {
        AppLogger.insights('InsightsNotifier: generation skipped (offline); cached dashboard kept');
      } else {
        AppLogger.error('InsightsNotifier: generation failed', error: e);
      }
    } finally {
      if (requestEpoch == _sessionEpoch) {
        _isGenerating = false;
        notifyListeners();
      }
    }
  }

  void _onDataUpdated() {
    _readinessCountsDebounce?.cancel();
    _readinessCountsDebounce = Timer(const Duration(seconds: 2), () {
      if (!_disposed) _fetchReadinessCounts();
    });
  }

  void _scheduleGeneration() {
    if (!_readinessCountsLoaded) return;
    final activeUid = _activeUid;
    if (activeUid != null && _generateInsightUseCase.hasGeneratedToday(activeUid, personalized: isSufficient)) {
      _savePatternGenerationSkip('daily_refresh_guard', 'New journal data arrived, but the local daily refresh limit had already been reached. Pattern detection did not run again.')
          .catchError((error) => AppLogger.warning('Could not record pattern generation cooldown: $error'));
      return;
    }
    _generationDebounce?.cancel();
    _generationDebounce = Timer(const Duration(seconds: 5), () {
      generateNewInsight().catchError((e, st) {
        AppLogger.error('InsightsNotifier: background generation failed', error: e, stackTrace: st);
      });
    });
  }

  void _onSessionReset() {
    _sessionEpoch++;
    _generationDebounce?.cancel();
    _readinessCountsDebounce?.cancel();
    _interpretationDayReset?.cancel();
    _interpretationDayReset = null;
    _bootstrapAttempted = false;
    _hasSeenDashboardState = false;
    _recentMeals = 0;
    _readinessCountsLoaded = false;
    _countsError = null;
    _recentSymptoms = 0;
    _loadError = null;
    _generationError = null;
    _aiInterpretationError = null;
    _isGeneratingAiInterpretation = false;
    _lastAiInterpretation = null;
    _lastAiInterpretationUid = null;
    _isLoading = false;
    _isGenerating = false;
    _state = const InsightsDashboardState();
    _insightHistory = [];
    _activeExperiment = null;
    _latestScoreRecord = null;
    _betterFoodSwaps = const [];
    _isLoadingBetterFoodSwaps = false;
    _betterFoodSwapsRequestKey = null;
    _dashboardSub?.cancel();
    _experimentSub?.cancel();
    _scoreSub?.cancel();
    notifyListeners();
  }
}
