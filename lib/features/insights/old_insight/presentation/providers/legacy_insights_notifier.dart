part of 'package:gutgood/features/insights/presentation/providers/insights_notifier.dart';

/// APIs for Insights features archived under `old_insight/`.
///
/// This extension stays in the notifier library so archived screens can keep
/// calling these APIs without making them part of the active notifier surface.
extension LegacyInsightsNotifier on InsightsNotifier {
  Future<Map<String, dynamic>?> getPatternGenerationDebugReport() async =>
      _generateInsightUseCase.getLastPatternGenerationDebugReport(_activeUid ?? _state.latestInsight?.uid);

  bool get isGeneratingAiInterpretation => _isGeneratingAiInterpretation;
  String? get aiInterpretationError => _aiInterpretationError;

  InsightAiInterpretation? aiInterpretationFor(AIInsight insight) {
    final now = DateTime.now();
    final persisted = insight.aiInterpretation;
    if (persisted?.wasGeneratedOn(now) == true) return persisted;

    final local = _lastAiInterpretation;
    if (local == null || !local.wasGeneratedOn(now) || _lastAiInterpretationUid != insight.uid) return null;
    return local;
  }

  /// Runs the old optional AI explanation flow over deterministic findings.
  Future<void> generateAiInterpretation(AIInsight insight) async {
    if (_isGeneratingAiInterpretation || aiInterpretationFor(insight) != null) return;
    final requestUid = insight.uid;
    if (requestUid == null || requestUid.isEmpty || (_activeUid != null && _activeUid != requestUid)) {
      _aiInterpretationError = 'Refresh Insights and try again with the current saved findings.';
      notifyListeners();
      return;
    }
    final requestEpoch = _sessionEpoch;
    if (_isGenerating) {
      _aiInterpretationError = 'Wait for the current Insight refresh to finish, then try again.';
      notifyListeners();
      return;
    }

    _scheduleInterpretationDayReset();
    _isGeneratingAiInterpretation = true;
    _aiInterpretationError = null;
    notifyListeners();

    try {
      final patternCount = GenerateInsightAiInterpretationUseCase.eligiblePatterns(insight).length;
      await _analyticsService.logEvent(name: 'insight_ai_interpretation_requested', parameters: {'pattern_count': patternCount});
      final interpretation = await _generateInsightAiInterpretationUseCase.execute(insight);
      if (requestEpoch == _sessionEpoch) {
        _lastAiInterpretation = interpretation;
        _lastAiInterpretationUid = insight.uid;
      }
    } catch (error) {
      if (requestEpoch == _sessionEpoch) {
        if (error is AiQuotaExceededException) {
          _aiInterpretationError = 'The pattern summary limit was reached. Your findings are unchanged.';
        } else if (error is AiAuthException) {
          _aiInterpretationError = 'Please sign in to request a pattern summary.';
        } else if (error is StateError && error.message.toString().contains('changed before')) {
          _aiInterpretationError = 'Your Insight refreshed while this was running. Review the latest findings and try again.';
        } else {
          _aiInterpretationError = 'The pattern summary could not be generated. Your findings are unchanged.';
        }
      }
      AppLogger.insights('Optional AI Insight explanation failed; deterministic Insight remains available.');
    } finally {
      if (requestEpoch == _sessionEpoch) {
        _isGeneratingAiInterpretation = false;
        notifyListeners();
      }
    }
  }

  void _scheduleInterpretationDayReset() {
    final now = DateTime.now();
    final nextLocalDay = DateTime(now.year, now.month, now.day + 1);
    _interpretationDayReset?.cancel();
    _interpretationDayReset = Timer(nextLocalDay.difference(now), () {
      notifyListeners();
      if (!_disposed) _scheduleInterpretationDayReset();
    });
  }

  GutExperiment? get activeExperiment => _activeExperiment;

  /// Loads experiment data only when a future archived screen requests it.
  Future<void> loadActiveExperiment() async {
    final requestEpoch = _sessionEpoch;
    try {
      final experiment = await _repository.getActiveExperiment();
      if (requestEpoch != _sessionEpoch) return;
      _activeExperiment = experiment;
      notifyListeners();
    } catch (error) {
      if (requestEpoch != _sessionEpoch) return;
      if (error.toString().contains('permission-denied')) {
        AppLogger.debug('InsightsNotifier: Fetch active experiment skipped (permission-denied)');
      } else {
        AppLogger.error('InsightsNotifier: Failed to fetch active experiment', error: error);
      }
    }
  }

  /// Starts the experiment stream only when a future archived screen requests it.
  void watchActiveExperiment() {
    final requestEpoch = _sessionEpoch;
    _experimentSub?.cancel();
    _experimentSub = _repository.getActiveExperimentStream().listen(
      (experiment) {
        if (requestEpoch != _sessionEpoch) return;
        _activeExperiment = experiment;
        notifyListeners();
      },
      onError: (error) {
        if (requestEpoch != _sessionEpoch) return;
        if (error.toString().contains('permission-denied')) {
          AppLogger.debug('InsightsNotifier: Experiment stream permission denied');
        } else {
          AppLogger.error('InsightsNotifier: Experiment stream error', error: error);
        }
      },
    );
  }

  Future<void> startExperiment(InsightAction action, {int targetDays = 7, String? triggerFood}) async {
    final now = DateTime.now();
    final experiment = GutExperiment(
      id: 'exp_${now.millisecondsSinceEpoch}',
      actionId: action.id,
      title: action.title,
      hypothesis: action.description,
      targetDays: targetDays,
      startDate: now,
      endDate: now.add(Duration(days: targetDays)),
      status: 'active',
      triggerFood: triggerFood ?? (action.relatedFoodIds.isNotEmpty ? action.relatedFoodIds.first : null),
      baselineSymptomRate: action.impactLevel,
    );

    _activeExperiment = experiment;
    notifyListeners();
    try {
      await _repository.saveActiveExperiment(experiment);
      await _analyticsService.logEvent(name: 'gut_experiment_started', parameters: {'title': action.title, 'target_days': targetDays});
    } catch (error) {
      AppLogger.error('InsightsNotifier: Failed to save active experiment', error: error);
    }
  }

  Future<void> recordDailyCheckIn({required bool adhered, required bool hadSymptoms, String? notes}) async {
    final experiment = _activeExperiment;
    if (experiment == null) return;

    final now = DateTime.now();
    final dateKey = '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    final checkIn = ExperimentDailyCheckIn(date: dateKey, adhered: adhered, hadSymptoms: hadSymptoms, notes: notes);
    final updatedCheckIns = Map<String, ExperimentDailyCheckIn>.from(experiment.checkIns)..[dateKey] = checkIn;
    final updatedExperiment = experiment.copyWith(checkIns: updatedCheckIns);

    _activeExperiment = updatedExperiment;
    notifyListeners();
    try {
      await _repository.updateExperimentCheckIn(experiment.id, dateKey, adhered, hadSymptoms);
      await _analyticsService.logEvent(name: 'gut_experiment_check_in', parameters: {'experiment_id': experiment.id, 'adhered': adhered, 'had_symptoms': hadSymptoms});

      if (updatedExperiment.completedCheckInsCount >= updatedExperiment.targetDays) {
        final adheredDays = updatedExperiment.adheredCount;
        final freeDays = updatedExperiment.symptomFreeCount;
        final outcome = 'Completed $adheredDays of ${updatedExperiment.targetDays} test days successfully. Enjoyed $freeDays symptom-free days!';
        await completeActiveExperiment(outcomeSummary: outcome);
      }
    } catch (error) {
      AppLogger.error('InsightsNotifier: Failed to record experiment check-in', error: error);
    }
  }

  Future<void> completeActiveExperiment({String? outcomeSummary}) async {
    final experiment = _activeExperiment;
    if (experiment == null) return;

    final outcome = outcomeSummary ?? 'Test successfully completed!';
    _activeExperiment = experiment.copyWith(status: 'completed', completedOutcome: outcome);
    notifyListeners();
    try {
      await _repository.completeExperiment(experiment.id, outcome);
      await _analyticsService.logEvent(name: 'gut_experiment_completed', parameters: {'experiment_id': experiment.id});
    } catch (error) {
      AppLogger.error('InsightsNotifier: Failed to complete experiment', error: error);
    }
  }

  Future<void> cancelActiveExperiment() async {
    final experiment = _activeExperiment;
    if (experiment == null) return;

    _activeExperiment = null;
    notifyListeners();
    try {
      await _repository.completeExperiment(experiment.id, 'Cancelled');
      await _analyticsService.logEvent(name: 'gut_experiment_cancelled', parameters: {'experiment_id': experiment.id});
    } catch (error) {
      AppLogger.error('InsightsNotifier: Failed to cancel experiment', error: error);
    }
  }
}
