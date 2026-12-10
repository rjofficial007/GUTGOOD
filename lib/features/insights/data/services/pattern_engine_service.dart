import 'dart:isolate';

import 'package:gutgood/core/ai/classification/explicit_symptom_report_detector.dart';
import 'package:gutgood/core/ai/protocol/ai_constants.dart';
import 'package:gutgood/core/models/models.dart';
import 'package:gutgood/core/utils/logger_service.dart';
import 'package:gutgood/features/insights/domain/utils/insight_eligibility.dart';
import 'package:gutgood/infrastructure/firebase/firestore/history_firestore_service.dart';
import 'package:gutgood/infrastructure/firebase/firestore/insight_firestore_service.dart';

abstract class PatternEngineService {
  Future<List<BodyPattern>> runAnalysis({List<MealLog>? mealData, List<SymptomLog>? symptomData, List<ScanResult>? scanData, bool persistResults = true});
}

/// Optional diagnostics exposed by the deterministic pattern detector.
/// Keeping this separate from [PatternEngineService] means existing fakes and
/// alternate implementations do not need to implement debug-only behavior.
abstract class PatternGenerationDiagnosticsSource {
  PatternDiagnosticsReport? get lastPatternGenerationDiagnostics;
}

class PatternEngineServiceImpl implements PatternEngineService, PatternGenerationDiagnosticsSource {
  PatternEngineServiceImpl({required HistoryFirestoreService historyFirestoreService, required InsightFirestoreService insightFirestoreService})
    : _historyFirestoreService = historyFirestoreService,
      _insightFirestoreService = insightFirestoreService;

  PatternEngineServiceImpl._computeOnly() : _historyFirestoreService = null, _insightFirestoreService = null;

  final HistoryFirestoreService? _historyFirestoreService;
  final InsightFirestoreService? _insightFirestoreService;

  /// P1-7: the analysis looks back a fixed TIME window (not just "last N
  /// logs"), so heavy and light loggers get comparable statistics. Range-on-
  /// createdAt needs no new Firestore index: the existing (type ==, createdAt
  /// orderBy) composite already serves it.
  static const _analysisWindowDays = 30;
  // Two repeats on separate days can surface as an early, low-confidence
  // signal. Medium confidence still requires three observations on three days.
  static const _minFrequency = 2;
  static const _isolateLogThreshold = 25;

  Map<String, dynamic>? _lastPatternGenerationDiagnosticsMap;

  @override
  PatternDiagnosticsReport? get lastPatternGenerationDiagnostics => _lastPatternGenerationDiagnosticsMap != null ? PatternDiagnosticsReport.fromMap(_lastPatternGenerationDiagnosticsMap!) : null;

  /// P1-7: per-detector timing windows, exact [Duration] comparisons (the
  /// old `inHours <= N` checks leaked almost an extra hour via truncation).
  static const _bloatWindow = Duration(hours: 4);
  static const _energyWindow = Duration(hours: 4);
  static const _headacheWindow = Duration(hours: 6);
  static const _digestionWindow = Duration(hours: 6);
  static const _fullnessWindow = Duration(hours: 3);

  @override
  Future<List<BodyPattern>> runAnalysis({List<MealLog>? mealData, List<SymptomLog>? symptomData, List<ScanResult>? scanData, bool persistResults = true}) async {
    final startedAt = DateTime.now();
    final stopwatch = Stopwatch()..start();
    AppLogger.insights(
      '========== PATTERN GENERATION START ========== deviceTime=$startedAt (${startedAt.timeZoneName}, UTC${startedAt.timeZoneOffset}); windowDays=$_analysisWindowDays; minFrequency=$_minFrequency; mealSymptomWindows={bloating:$_bloatWindow, energy:$_energyWindow, headache:$_headacheWindow, digestion:$_digestionWindow, fullness:$_fullnessWindow}',
    );

    final since = startedAt.subtract(const Duration(days: _analysisWindowDays));
    final fetchedMeals = mealData ?? await _historyFirestoreService!.getRecentMealLogs(since: since, throwOnError: true);
    final fetchedScans = scanData ?? await _historyFirestoreService!.getRecentScans(since: since, throwOnError: true);
    final candidateJournalMeals = fetchedMeals.where((meal) => !meal.createdAt.isAfter(startedAt) && !meal.eventTime.isAfter(startedAt) && !meal.createdAt.isBefore(since)).toList();
    final scanHistory = fetchedScans.where((scan) => !scan.createdAt.isAfter(startedAt) && !scan.createdAt.isBefore(since)).toList();
    // Resolve photos by stable scan linkage, never by a similar food name.
    // Include older source scans supplied for recently confirmed meals.
    final photoSources = {
      for (final scan in fetchedScans)
        if (scan.scanId?.trim().isNotEmpty == true && !scan.createdAt.isAfter(startedAt)) scan.scanId!.trim(): scan,
    };
    final journalMeals = confirmedFoodMeals(meals: candidateJournalMeals, scans: scanHistory).map((meal) {
      final scan = photoSources[meal.scanId?.trim()];
      final uploadedFoodPhoto = scan?.isBarcodeScan == true ? null : scan?.userImageUrl?.trim();
      final mealPhoto = meal.photoUrl?.trim();
      final scanPhoto = scan?.displayImageUrl?.trim();
      final photo = uploadedFoodPhoto?.isNotEmpty == true
          ? uploadedFoodPhoto
          : mealPhoto?.isNotEmpty == true
          ? mealPhoto
          : scanPhoto;
      return photo?.isNotEmpty == true ? meal.copyWith(photoUrl: photo) : meal;
    }).toList();

    // Only scans explicitly confirmed as eaten can use the scan-only fallback;
    // informational scans stay in scan history without entering patterns.
    final scanMeals = standaloneScanRecords(meals: journalMeals, scans: scanHistory).map((s) => s.toMealLog()).toList();
    final meals = [...journalMeals, ...scanMeals];

    final fetchedSymptoms = symptomData ?? await _historyFirestoreService!.getRecentSymptomLogs(since: since, throwOnError: true);
    final allSymptoms = fetchedSymptoms.where((symptom) => !symptom.createdAt.isAfter(startedAt) && !symptom.eventTime.isAfter(startedAt) && !symptom.createdAt.isBefore(since)).toList();
    // P2-4: keyword-guessed symptoms (no structured AI entry, no user numbers)
    // are excluded from corroboration until a confirmation flow exists. They
    // still render in chat/history and still feed the insight journal text.
    final symptoms = allSymptoms.where(isEligibleInsightSymptom).toList();

    _lastPatternGenerationDiagnosticsMap = {
      'startedAt': startedAt.toIso8601String(),
      'status': 'running',
      'analysisWindowDays': _analysisWindowDays,
      'minimumFrequency': _minFrequency,
      'distinctDaysRequired': _minFrequency,
      'timingMatchRule': 'A stored meal link is preferred. Without a link, both the meal and symptom need user-confirmed occurred-at times and the symptom must fall inside its detector window.',
      'symptomWindowsHours': {
        'bloating': _bloatWindow.inHours,
        'energy': _energyWindow.inHours,
        'headache': _headacheWindow.inHours,
        'digestion': _digestionWindow.inHours,
        'fullness': _fullnessWindow.inHours,
      },
      'counts': {
        'confirmedMeals': journalMeals.length,
        'excludedUnconfirmedMeals': candidateJournalMeals.length - journalMeals.length,
        'standaloneConfirmedScans': scanMeals.length,
        'combinedMeals': meals.length,
        'allSymptoms': allSymptoms.length,
        'eligibleSymptoms': symptoms.length,
        'excludedIneligibleSymptoms': allSymptoms.length - symptoms.length,
        'excludedFutureMeals': fetchedMeals.length - candidateJournalMeals.length,
        'excludedFutureSymptoms': fetchedSymptoms.length - allSymptoms.length,
      },
      'mealEvents': meals.take(10).map((meal) => {'foods': meal.items, 'eventTime': meal.eventTime.toIso8601String(), 'occurredAtProvenance': meal.occurredAtProvenance ?? 'unknown'}).toList(),
      'symptomEvents': allSymptoms
          .take(10)
          .map(
            (symptom) => {
              'symptom': symptom.symptom,
              'eligible': isEligibleInsightSymptom(symptom),
              'eventTime': symptom.eventTime.toIso8601String(),
              'occurredAtProvenance': symptom.occurredAtProvenance ?? 'unknown',
            },
          )
          .toList(),
    };

    AppLogger.data('PATTERN GENERATION INPUT', {
      'startedAtDeviceLocal': startedAt.toIso8601String(),
      'windowStart': since.toIso8601String(),
      'windowDays': _analysisWindowDays,
      'minimumFrequency': _minFrequency,
      'counts': {
        'journalMeals': journalMeals.length,
        'excludedUnconfirmedScanMeals': candidateJournalMeals.length - journalMeals.length,
        'excludedFutureMeals': fetchedMeals.length - candidateJournalMeals.length,
        'scans': scanHistory.length,
        'excludedFutureScans': fetchedScans.length - scanHistory.length,
        'legacyStandaloneScanMeals': scanMeals.length,
        'combinedMeals': meals.length,
        'allSymptoms': allSymptoms.length,
        'excludedFutureSymptoms': fetchedSymptoms.length - allSymptoms.length,
        'excludedIneligibleSymptoms': allSymptoms.length - symptoms.length,
        'correlationSymptoms': symptoms.length,
      },
      'mealEvents': meals
          .map(
            (meal) => {
              'id': meal.journalEntryId ?? meal.firestoreId,
              'items': meal.items,
              'createdAt': meal.createdAt.toIso8601String(),
              'eventTime': meal.eventTime.toIso8601String(),
              if (meal.foodTags.isNotEmpty) 'foodTags': meal.foodTags,
              if (meal.occurredAtProvenance != null) 'occurredAtProvenance': meal.occurredAtProvenance,
            },
          )
          .toList(),
      'symptomEvents': allSymptoms
          .map(
            (symptom) => {
              'id': symptom.journalEntryId ?? symptom.firestoreId,
              'symptom': symptom.symptom,
              if (symptom.severity != null) 'severity': symptom.severity,
              if (symptom.mood != null) 'mood': symptom.mood,
              if (symptom.sleep != null) 'sleep': symptom.sleep,
              'createdAt': symptom.createdAt.toIso8601String(),
              'eventTime': symptom.eventTime.toIso8601String(),
              if (symptom.provenance?.trim().isNotEmpty == true) 'provenance': symptom.provenance,
              if (symptom.occurredAtProvenance != null) 'occurredAtProvenance': symptom.occurredAtProvenance,
            },
          )
          .toList(),
    });

    if (meals.isEmpty || symptoms.isEmpty) {
      AppLogger.insights('Pattern generation skipped: meals=${meals.length}, eligibleSymptoms=${symptoms.length}; clearing stale patterns.');
      _lastPatternGenerationDiagnosticsMap = {
        ...?_lastPatternGenerationDiagnosticsMap,
        'status': 'skipped',
        'reason': meals.isEmpty ? 'No confirmed food meals in the analysis window.' : 'No eligible, structured symptom check-ins in the analysis window.',
        'rawCandidateCount': 0,
        'coOccurrenceCollapsedCount': 0,
        'qualifiedPatternCount': 0,
        'patterns': const <Map<String, dynamic>>[],
      };
      if (persistResults) {
        await _savePatterns([]); // P1-7: clear stale patterns, same as no-match
      }
      AppLogger.data('PATTERN GENERATION OUTPUT', const <BodyPattern>[]);
      AppLogger.insights('Pattern generation complete: 0 patterns; elapsed=${stopwatch.elapsedMilliseconds}ms');
      return [];
    }

    // P1-7: honest span across BOTH collections, clamped to [1, window]. The
    // old meals-only span with a 7-day floor reported "7 days" for two days
    // of data.
    final earliestMeal = meals.map((m) => m.eventTime).reduce((a, b) => a.isBefore(b) ? a : b);
    final earliestSymptom = symptoms.map((s) => s.eventTime).reduce((a, b) => a.isBefore(b) ? a : b);
    final earliest = earliestMeal.isBefore(earliestSymptom) ? earliestMeal : earliestSymptom;
    final timeframeDays = DateTime.now().difference(earliest).inDays.clamp(1, _analysisWindowDays);

    final computation = await _computeCandidates(meals: meals, symptoms: symptoms, timeframeDays: timeframeDays);
    final rawPatterns = computation.$1;
    final collapsedPatterns = computation.$2;
    final allPatterns = computation.$3;

    AppLogger.insights(
      'Detector results: raw=${rawPatterns.length}, afterCoOccurrenceCollapse=${collapsedPatterns.length}, passedEvidenceThreshold=${allPatterns.length}, timeframeDays=$timeframeDays; detectors=bloating,energy,headache,digestion,fullness,sleep',
    );
    if (allPatterns.isNotEmpty) {
      AppLogger.insights('Found ${allPatterns.length} meaningful patterns.');
      if (persistResults) await _savePatterns(allPatterns);
    } else {
      AppLogger.insights('No patterns reached the threshold.');
      if (persistResults) {
        await _savePatterns([]); // Clear stale patterns if any
      }
    }

    _lastPatternGenerationDiagnosticsMap = {
      ...?_lastPatternGenerationDiagnosticsMap,
      'status': allPatterns.isEmpty ? 'completed_no_patterns' : 'completed_with_patterns',
      'reason': allPatterns.isNotEmpty
          ? 'One or more candidate associations met the repeated-evidence threshold.'
          : rawPatterns.isEmpty
          ? 'No candidate association matched the supported symptom timing and meal-link rules.'
          : collapsedPatterns.isEmpty
          ? 'Candidate associations were merged because the foods appeared together in the same meals.'
          : 'Candidates did not meet the minimum evidence: at least $_minFrequency observations on $_minFrequency distinct days.',
      'timeframeDays': timeframeDays,
      'rawCandidateCount': rawPatterns.length,
      'coOccurrenceCollapsedCount': collapsedPatterns.length,
      'qualifiedPatternCount': allPatterns.length,
      'rawCandidates': rawPatterns.take(10).map(_diagnosticPatternSummary).toList(),
      'groupedCandidates': collapsedPatterns.take(10).map(_diagnosticPatternSummary).toList(),
      'patterns': allPatterns.take(10).map(_diagnosticPatternSummary).toList(),
    };

    AppLogger.data('PATTERN GENERATION OUTPUT', allPatterns.map((pattern) => pattern.toMap()).toList());
    AppLogger.insights('Pattern generation complete: ${allPatterns.length} patterns saved; elapsed=${stopwatch.elapsedMilliseconds}ms');
    return allPatterns;
  }

  Future<(List<BodyPattern>, List<BodyPattern>, List<BodyPattern>)> _computeCandidates({required List<MealLog> meals, required List<SymptomLog> symptoms, required int timeframeDays}) async {
    if (meals.length + symptoms.length <= _isolateLogThreshold) {
      return _computeCandidatesSynchronously(meals: meals, symptoms: symptoms, timeframeDays: timeframeDays);
    }

    try {
      return await Isolate.run(() {
        final worker = PatternEngineServiceImpl._computeOnly();
        return worker._computeCandidatesSynchronously(meals: meals, symptoms: symptoms, timeframeDays: timeframeDays);
      });
    } catch (error) {
      AppLogger.insights('Pattern computation isolate unavailable; retrying on the current isolate: $error');
      return _computeCandidatesSynchronously(meals: meals, symptoms: symptoms, timeframeDays: timeframeDays);
    }
  }

  (List<BodyPattern>, List<BodyPattern>, List<BodyPattern>) _computeCandidatesSynchronously({required List<MealLog> meals, required List<SymptomLog> symptoms, required int timeframeDays}) {
    final rawPatterns = [
      ..._detectBloatingPatterns(meals, symptoms, timeframeDays: timeframeDays),
      ..._detectEnergyPatterns(meals, symptoms, timeframeDays: timeframeDays),
      ..._detectHeadachePatterns(meals, symptoms, timeframeDays: timeframeDays),
      ..._detectDigestionPatterns(meals, symptoms, timeframeDays: timeframeDays),
      ..._detectFullnessPatterns(meals, symptoms, timeframeDays: timeframeDays),
      ..._detectSleepPatterns(meals, symptoms, timeframeDays: timeframeDays),
      ..._detectSymptomPattern(
        type: 'acne',
        reaction: 'Acne Breakouts',
        keywords: const ['acne', 'breakout', 'skin'],
        window: _digestionWindow,
        meals: meals,
        symptoms: symptoms,
        timeframeDays: timeframeDays,
      ),
      ..._detectSymptomPattern(
        type: 'cramps',
        reaction: 'Period Cramps',
        keywords: const ['cramp', 'period cramp', 'menstrual cramp'],
        window: _digestionWindow,
        meals: meals,
        symptoms: symptoms,
        timeframeDays: timeframeDays,
      ),
      ..._detectSymptomPattern(type: 'pms', reaction: 'PMS', keywords: const ['pms', 'premenstrual'], window: _digestionWindow, meals: meals, symptoms: symptoms, timeframeDays: timeframeDays),
      ..._detectSymptomPattern(
        type: 'constipation',
        reaction: 'Constipation',
        keywords: const ['constipation', 'constipated'],
        window: _digestionWindow,
        meals: meals,
        symptoms: symptoms,
        timeframeDays: timeframeDays,
      ),
      ..._detectSymptomPattern(
        type: 'nausea',
        reaction: 'Nausea',
        keywords: const ['nausea', 'nauseous', 'queasy', 'vomit'],
        window: _digestionWindow,
        meals: meals,
        symptoms: symptoms,
        timeframeDays: timeframeDays,
      ),
      ..._detectSymptomPattern(
        type: 'gas',
        reaction: 'Gas',
        keywords: const ['gas', 'flatulence', 'gassy', 'burp', 'belch'],
        window: _bloatWindow,
        meals: meals,
        symptoms: symptoms,
        timeframeDays: timeframeDays,
      ),
      ..._detectSymptomPattern(
        type: 'diarrhea',
        reaction: 'Diarrhea',
        keywords: const ['diarrhea', 'diarrhoea', 'loose stool'],
        window: _digestionWindow,
        meals: meals,
        symptoms: symptoms,
        timeframeDays: timeframeDays,
      ),
      ..._detectSymptomPattern(
        type: 'acid_reflux',
        reaction: 'Acid Reflux',
        keywords: const ['acid reflux', 'reflux', 'heartburn'],
        window: _digestionWindow,
        meals: meals,
        symptoms: symptoms,
        timeframeDays: timeframeDays,
      ),
      ..._detectSymptomPattern(
        type: 'brain_fog',
        reaction: 'Brain Fog',
        keywords: const ['brain fog', 'foggy', 'cloudy head'],
        window: _headacheWindow,
        meals: meals,
        symptoms: symptoms,
        timeframeDays: timeframeDays,
      ),
      ..._detectSymptomPattern(
        type: 'food_cravings',
        reaction: 'Food Cravings',
        keywords: const ['craving', 'cravings', 'crav'],
        window: _energyWindow,
        meals: meals,
        symptoms: symptoms,
        timeframeDays: timeframeDays,
      ),
      ..._detectCustomUnlistedSymptomPatterns(meals: meals, symptoms: symptoms, timeframeDays: timeframeDays),
    ];
    // A symptom after a meal containing several foods does not establish that
    // each item was independently causal. Collapse those exposures into one
    // conservative combination candidate before handing evidence to Insights.
    final collapsedPatterns = _collapseCoOccurringPatterns(rawPatterns, meals);
    final allPatterns = collapsedPatterns.where(_meetsEvidenceThreshold).toList();
    if (allPatterns.isNotEmpty) {
      int rank(String confidence) => confidence == BodyPattern.confidenceMedium ? 0 : 1;
      allPatterns.sort((a, b) {
        final rankComparison = rank(a.confidence).compareTo(rank(b.confidence));
        if (rankComparison != 0) return rankComparison;
        return b.frequency.compareTo(a.frequency);
      });
    }
    return (rawPatterns, collapsedPatterns, allPatterns);
  }

  Map<String, dynamic> _diagnosticPatternSummary(BodyPattern pattern) => {
    'trigger': pattern.trigger,
    'reaction': pattern.reaction,
    'frequency': pattern.frequency,
    'confidence': pattern.confidence,
    'distinctDays': pattern.occurrences.map((occurrence) => occurrence.date).toSet().length,
    'dates': pattern.occurrences.map((occurrence) => occurrence.date).toSet().take(5).toList(),
  };

  /// Passive logging has no explicit symptom-free check-in, so an absent
  /// symptom document is unknown rather than a negative outcome. These tiers
  /// describe repeated observations only; this engine cannot assign High.
  String _getConfidence({required int frequency, required int distinctDays}) {
    if (frequency >= 3 && distinctDays >= 3) {
      return BodyPattern.confidenceMedium;
    }
    return BodyPattern.confidenceLow;
  }

  bool _meetsEvidenceThreshold(BodyPattern pattern) => pattern.frequency >= _minFrequency && pattern.occurrences.map((occurrence) => occurrence.date).toSet().length >= _minFrequency;

  int _distinctDays(Iterable<MealLog> meals) => meals
      .map((meal) {
        final date = meal.eventTime.toLocal();
        return '${date.year}-${date.month}-${date.day}';
      })
      .toSet()
      .length;

  /// P1-7: normalizes food-item keys so "Pizza", "pizza " and "2x Pizza" group
  /// together instead of fragmenting into separate triggers.
  static final _quantityPrefix = RegExp(r'^\s*(?:\d+\s*(?:x|×)?\s*|an?\s+)?', caseSensitive: false);
  static final _whitespaceRun = RegExp(r'\s+');
  String _foodKey(String item) => item.toLowerCase().replaceAll(_quantityPrefix, '').replaceAll(_whitespaceRun, ' ').trim();

  /// P1-7: unlinked symptoms must be strictly after [meal.eventTime] within
  /// [window], sorted ASCENDING by event time. An explicit same-turn or
  /// nearest-meal journal link is authoritative over clock-only matching.
  List<SymptomLog> _symptomsAfter(List<SymptomLog> logs, MealLog meal, Duration window) {
    final mealId = meal.journalEntryId ?? meal.firestoreId;
    return logs.where((s) {
      final symptomLink = s.lastMealFirestoreId ?? (s.journalEntryId == mealId ? s.journalEntryId : null);
      final explicitMealMention = _explicitlyMentionsMeal(s, meal);
      final gap = s.eventTime.difference(meal.eventTime);
      if (symptomLink != null && symptomLink.isNotEmpty) {
        // Preserve links unless user-entered food context contradicts one; chat
        // meal links can point at the latest meal even when the report names a
        // different food. Limit that correction to the detector's time window.
        if (mealId != null && symptomLink == mealId) {
          return !explicitMealMention.isContradiction;
        }
        return _hasUserConfirmedTiming(meal, s) && explicitMealMention.matches && gap.abs() <= window;
      }
      if (!_hasUserConfirmedTiming(meal, s)) return false;
      return !gap.isNegative && gap <= window;
    }).toList()..sort((a, b) => a.eventTime.compareTo(b.eventTime));
  }

  bool _hasUserConfirmedTiming(MealLog meal, SymptomLog symptom) =>
      meal.occurredAt != null && symptom.occurredAt != null && meal.occurredAtProvenance == OccurrenceProvenance.user && symptom.occurredAtProvenance == OccurrenceProvenance.user;

  ({bool matches, bool isContradiction}) _explicitlyMentionsMeal(SymptomLog symptom, MealLog meal) {
    final notes = _foodKey('${symptom.foodName ?? ''} ${symptom.notes ?? ''}');
    if (notes.isEmpty) return (matches: false, isContradiction: false);
    final mealItems = meal.items.map(_foodKey).where((item) => item.length >= 4).toSet();
    final mentionsMeal = mealItems.any(notes.contains);
    final foodName = _foodKey(symptom.foodName ?? '');
    final explicitFoodContext = foodName.isNotEmpty ? foodName : RegExp(r'\b(?:after eating|after having|after consuming|ate)\s+([a-z0-9 ]{4,})').firstMatch(notes)?.group(1)?.trim() ?? '';
    // Generic wording like "after eating a meal" cannot override a stored link.
    final namesOtherMeal = explicitFoodContext.isNotEmpty && explicitFoodContext != 'meal' && explicitFoodContext != 'food' && !mentionsMeal;
    return (matches: mentionsMeal, isContradiction: namesOtherMeal);
  }

  /// Finds co-occurring items that should be treated as one exposure
  /// candidate. The final collapse step uses this list to avoid publishing
  /// each ingredient from the same meal as an independent cause (cap 3 total).
  List<String> _involvedFoods(String triggerKey, List<MealLog> symptomaticMeals) {
    final counts = <String, int>{};
    for (final meal in symptomaticMeals) {
      for (final item in meal.items.map(_foodKey).toSet()) {
        if (item == triggerKey || item.isEmpty) continue;
        counts[item] = (counts[item] ?? 0) + 1;
      }
    }
    // Keep ingredients only when every supporting meal contains them. Partial
    // scan detail must not discard occurrences of the repeated meal itself.
    final threshold = symptomaticMeals.length;
    final co = counts.entries.where((e) => e.value >= threshold).map((e) => e.key).toList()..sort((a, b) => counts[b]!.compareTo(counts[a]!));
    return [triggerKey, ...co.take(2)];
  }

  List<BodyPattern> _collapseCoOccurringPatterns(List<BodyPattern> patterns, List<MealLog> meals) {
    final collapsed = <BodyPattern>[];
    final seen = <String>{};

    for (final pattern in patterns) {
      final involvedKeys = <String>[];
      for (final food in pattern.involvedFoods.map(_foodKey)) {
        if (food.isNotEmpty && !involvedKeys.contains(food)) {
          involvedKeys.add(food);
        }
      }
      if (involvedKeys.length < 2) {
        collapsed.add(pattern);
        continue;
      }

      final combinationMeals = meals.where((meal) => _mealContainsAll(meal, involvedKeys)).toList();
      final combinationMealIds = combinationMeals.map((meal) => meal.journalEntryId ?? meal.firestoreId ?? meal.eventTime.toIso8601String()).toSet();
      final combinationOccurrences = pattern.occurrences.where((occurrence) => combinationMealIds.contains(occurrence.mealId)).toList();
      if (combinationOccurrences.length < _minFrequency) {
        // The individual trigger did not have enough exact combination
        // evidence. Suppress it rather than publishing an independent claim.
        continue;
      }

      final sortedKeys = List<String>.from(involvedKeys)..sort();
      final groupKey = '${pattern.type}|${pattern.reaction}|${sortedKeys.join('|')}';
      if (!seen.add(groupKey)) continue;

      final frequency = combinationOccurrences.length;
      final totalSimilarMeals = combinationMeals.length;
      final distinctDays = combinationOccurrences.map((occurrence) => occurrence.date).toSet().length;
      final label = involvedKeys.map(_capitalize).join(' + ');

      collapsed.add(
        BodyPattern(
          id: pattern.id,
          type: pattern.type,
          trigger: label,
          reaction: pattern.reaction,
          frequency: frequency,
          confidence: _getConfidence(frequency: frequency, distinctDays: distinctDays),
          confidenceScore: 0.0,
          description: '$frequency logs linked ${pattern.reaction.toLowerCase()} observations with meals containing $label. This is an observed association, not proof of cause.',
          involvedFoods: involvedKeys,
          relatedFoodIds: pattern.relatedFoodIds,
          recommendation: pattern.recommendation,
          updatedAt: pattern.updatedAt,
          occurrences: combinationOccurrences,
          commonFactors: pattern.commonFactors,
          totalSimilarMeals: totalSimilarMeals,
          timeframeDays: pattern.timeframeDays,
          typicalTiming: pattern.typicalTiming,
          typicalDelay: pattern.typicalDelay,
          impactDirection: pattern.impactDirection,
          impactLevel: pattern.impactLevel,
          evidenceRatio: 0.0,
          positiveCount: frequency,
          negativeCount: 0,
          schemaVersion: pattern.schemaVersion,
        ),
      );
    }
    // Prefer the repeated meal name over its ingredients when evidence overlaps.
    bool isMealName(BodyPattern p) => p.occurrences.any((o) => _foodKey(o.mealName.split(',').first) == _foodKey(p.trigger));
    collapsed.sort((a, b) {
      final named = (isMealName(b) ? 1 : 0).compareTo(isMealName(a) ? 1 : 0);
      return named != 0 ? named : b.frequency.compareTo(a.frequency);
    });
    final distinct = <BodyPattern>[];
    final distinctExposureSets = <String, List<Set<String>>>{};
    for (final pattern in collapsed) {
      final ids = pattern.occurrences.map((o) => o.mealId).whereType<String>().toSet();
      final overlapKey = '${pattern.type}\u0000${pattern.reaction}';
      final priorExposureSets = distinctExposureSets.putIfAbsent(overlapKey, () => []);
      // Keep one exposure set per accepted pattern so the overlap check does
      // not rebuild every prior pattern's meal-ID set for each candidate.
      if (ids.isNotEmpty && priorExposureSets.any((priorIds) => ids.where(priorIds.contains).length / ids.length >= 0.8)) {
        continue;
      }
      final positive = const ['High Energy', 'Satiety', 'Better Sleep'].contains(pattern.reaction);
      final keys = pattern.involvedFoods.isEmpty ? [_foodKey(pattern.trigger)] : (List<String>.from(pattern.involvedFoods)..sort());
      distinct.add(
        BodyPattern.fromMap({
          ...pattern.toMap(),
          'id': '${pattern.type}_${pattern.reaction}_${keys.join('_')}'.toLowerCase().replaceAll(RegExp('[^a-z0-9]+'), '_'),
          'confidenceScore': 0.0,
          'impactDirection': positive ? 'positive' : 'negative',
          'impactLevel': pattern.confidence == BodyPattern.confidenceHigh
              ? 'high'
              : pattern.confidence == BodyPattern.confidenceMedium
              ? 'moderate'
              : 'low',
        }),
      );
      priorExposureSets.add(ids);
    }
    return distinct;
  }

  bool _mealContainsAll(MealLog meal, List<String> foodKeys) {
    final mealKeys = meal.items.map(_foodKey).where((key) => key.isNotEmpty).toSet();
    return foodKeys.every(mealKeys.contains);
  }

  String _formatDate(DateTime date) {
    final m = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${m[date.month - 1]} ${date.day}';
  }

  String _formatTimeAfter(DateTime mealTime, DateTime symptomTime) {
    final diff = symptomTime.difference(mealTime);
    if (diff.inHours > 0) {
      final mins = diff.inMinutes % 60;
      if (mins >= 45) {
        return 'About ${diff.inHours + 1} hour${diff.inHours + 1 > 1 ? 's' : ''} later';
      }
      if (mins >= 15) return 'About ${diff.inHours}.5 hours later';
      return 'About ${diff.inHours} hour${diff.inHours > 1 ? 's' : ''} later';
    }
    if (diff.isNegative) return 'Timing unclear';
    if (diff.inMinutes == 0) return 'Less than 1 minute later';
    return '${diff.inMinutes} minute${diff.inMinutes == 1 ? '' : 's'} later';
  }

  String _capitalize(String s) => s.isEmpty ? '' : '${s[0].toUpperCase()}${s.substring(1)}';

  List<CommonFactor> _extractCommonFactors(List<MealLog> symptomaticMeals) {
    final factors = <String, int>{};
    for (final meal in symptomaticMeals) {
      for (final tag in meal.foodTags.toSet()) {
        final clean = tag.replaceAll('#', '').toLowerCase().trim();
        if (clean.isEmpty) continue;
        factors[clean] = (factors[clean] ?? 0) + 1;
      }
    }

    return factors.entries
        .where((e) => e.value >= (symptomaticMeals.length / 2))
        .map((e) {
          var icon = 'leaf';
          if (e.key.contains('dairy')) icon = 'milk';
          if (e.key.contains('fried')) icon = 'utensils';
          if (e.key.contains('carb') || e.key.contains('whole_grain')) {
            icon = 'wheat';
          }
          if (e.key.contains('sodium')) icon = 'droplet';
          final label = e.key.split('_').map(_capitalize).join(' ');
          return CommonFactor(label: label, icon: icon);
        })
        .take(5)
        .toList();
  }

  /// 1. Bloating Pattern
  List<BodyPattern> _detectBloatingPatterns(List<MealLog> meals, List<SymptomLog> symptoms, {required int timeframeDays}) {
    final foodToSymptomaticMeals = <String, List<MealLog>>{};
    final bloatingLogs = symptoms.where((s) => s.symptom.toLowerCase().contains('bloat')).toList();

    for (final meal in meals) {
      if (_symptomsAfter(bloatingLogs, meal, _bloatWindow).isNotEmpty) {
        for (final item in meal.items) {
          final key = _foodKey(item);
          if (key.isEmpty) continue;
          if (!foodToSymptomaticMeals.containsKey(key)) {
            foodToSymptomaticMeals[key] = [];
          }
          if (!foodToSymptomaticMeals[key]!.contains(meal)) {
            foodToSymptomaticMeals[key]!.add(meal);
          }
        }
      }
    }

    return foodToSymptomaticMeals.entries.where((e) => e.value.length >= _minFrequency).map((e) {
      final food = e.key;
      final symptomaticMeals = e.value;
      final totalSimilar = meals.where((m) => m.items.any((i) => _foodKey(i) == food)).length;

      return BodyPattern(
        type: BodyPattern.typeBloating,
        trigger: _capitalize(food),
        reaction: 'Bloating',
        frequency: symptomaticMeals.length,
        confidence: _getConfidence(frequency: symptomaticMeals.length, distinctDays: _distinctDays(symptomaticMeals)),
        description: '${symptomaticMeals.length} logged observations associated bloating with meals containing $food. This is an observed association, not proof of cause.',
        involvedFoods: _involvedFoods(food, symptomaticMeals),
        updatedAt: DateTime.now().toIso8601String(),
        totalSimilarMeals: totalSimilar,
        timeframeDays: timeframeDays,
        evidenceRatio: 0.0,
        positiveCount: symptomaticMeals.length,
        negativeCount: 0,
        occurrences: symptomaticMeals.map((m) {
          final s = _symptomsAfter(bloatingLogs, m, _bloatWindow).first;
          return _occurrence(m, s, 'Bloating');
        }).toList(),
        commonFactors: _extractCommonFactors(symptomaticMeals),
      );
    }).toList();
  }

  bool _reportsHighEnergy(SymptomLog log) => RegExp(r'^(energetic|energized|high energy)$', caseSensitive: false).hasMatch(log.symptom.trim());
  bool _reportsLowEnergy(SymptomLog log) => RegExp(r'^(low energy|fatigue|tired|sluggish|exhausted)$', caseSensitive: false).hasMatch(log.symptom.trim());

  PatternOccurrence _occurrence(MealLog meal, SymptomLog symptom, String reaction) {
    final gap = symptom.eventTime.difference(meal.eventTime);
    final knownTiming = _hasUserConfirmedTiming(meal, symptom);
    final recordedMealTime = knownTiming ? meal.eventTime : meal.createdAt;
    final label = knownTiming ? _formatTimeAfter(meal.eventTime, symptom.eventTime) : 'Timing not confirmed';
    return PatternOccurrence(
      date: recordedMealTime.toIso8601String().substring(0, 10),
      dateLabel: _formatDate(recordedMealTime),
      mealId: meal.journalEntryId ?? meal.firestoreId ?? meal.eventTime.toIso8601String(),
      mealName: meal.items.join(', '),
      imageUrl: meal.photoUrl,
      mealTime: meal.occurredAtProvenance == OccurrenceProvenance.user ? meal.eventTime.toIso8601String().substring(11, 16) : null,
      mealType: meal.mealType,
      reaction: reaction,
      symptomId: symptom.firestoreId,
      symptomSeverity: symptom.severity?.toString(),
      timeAfterMinutes: knownTiming && !gap.isNegative ? gap.inMinutes : null,
      timeAfterLabel: label,
      timeAfter: label,
      notes: symptom.notes,
    );
  }

  /// 2. Energy Pattern
  List<BodyPattern> _detectEnergyPatterns(List<MealLog> meals, List<SymptomLog> symptoms, {required int timeframeDays}) {
    final patterns = <BodyPattern>[];
    final energyLogs = symptoms.where((s) => _reportsHighEnergy(s) || _reportsLowEnergy(s)).toList();

    final highEnergyTriggers = <String, List<MealLog>>{};
    final lowEnergyTriggers = <String, List<MealLog>>{};

    for (final meal in meals) {
      // P1-7: the NEAREST reading after the meal (ascending sort), not
      // Firestore's newest-first `.first`.
      final nextSymptom = _symptomsAfter(energyLogs, meal, _energyWindow);

      if (nextSymptom.isNotEmpty) {
        final log = nextSymptom.first;
        for (final item in meal.items) {
          final key = _foodKey(item);
          if (key.isEmpty) continue;
          if (_reportsHighEnergy(log)) {
            if (!highEnergyTriggers.containsKey(key)) {
              highEnergyTriggers[key] = [];
            }
            if (!highEnergyTriggers[key]!.contains(meal)) {
              highEnergyTriggers[key]!.add(meal);
            }
          } else if (_reportsLowEnergy(log)) {
            if (!lowEnergyTriggers.containsKey(key)) {
              lowEnergyTriggers[key] = [];
            }
            if (!lowEnergyTriggers[key]!.contains(meal)) {
              lowEnergyTriggers[key]!.add(meal);
            }
          }
        }
      }
    }

    highEnergyTriggers.forEach((food, symptomaticMeals) {
      if (symptomaticMeals.length >= _minFrequency) {
        final totalSimilar = meals.where((m) => m.items.any((i) => _foodKey(i) == food)).length;
        patterns.add(
          BodyPattern(
            type: BodyPattern.typeEnergy,
            trigger: _capitalize(food),
            reaction: 'High Energy',
            frequency: symptomaticMeals.length,
            confidence: _getConfidence(frequency: symptomaticMeals.length, distinctDays: _distinctDays(symptomaticMeals)),
            description: '${symptomaticMeals.length} logged observations associated higher energy with meals containing $food. This is an observed association, not proof of cause.',
            involvedFoods: _involvedFoods(food, symptomaticMeals),
            updatedAt: DateTime.now().toIso8601String(),
            totalSimilarMeals: totalSimilar,
            timeframeDays: timeframeDays,
            evidenceRatio: 0.0,
            positiveCount: symptomaticMeals.length,
            negativeCount: 0,
            occurrences: symptomaticMeals.map((m) {
              final s = _symptomsAfter(energyLogs, m, _energyWindow).first;
              return _occurrence(m, s, 'Energized');
            }).toList(),
            commonFactors: _extractCommonFactors(symptomaticMeals),
          ),
        );
      }
    });

    lowEnergyTriggers.forEach((food, symptomaticMeals) {
      if (symptomaticMeals.length >= _minFrequency) {
        final totalSimilar = meals.where((m) => m.items.any((i) => _foodKey(i) == food)).length;
        patterns.add(
          BodyPattern(
            type: BodyPattern.typeEnergy,
            trigger: _capitalize(food),
            reaction: 'Energy Drop',
            frequency: symptomaticMeals.length,
            confidence: _getConfidence(frequency: symptomaticMeals.length, distinctDays: _distinctDays(symptomaticMeals)),
            description: '${symptomaticMeals.length} logged observations associated lower energy with meals containing $food. This is an observed association, not proof of cause.',
            involvedFoods: _involvedFoods(food, symptomaticMeals),
            updatedAt: DateTime.now().toIso8601String(),
            totalSimilarMeals: totalSimilar,
            timeframeDays: timeframeDays,
            evidenceRatio: 0.0,
            positiveCount: symptomaticMeals.length,
            negativeCount: 0,
            occurrences: symptomaticMeals.map((m) {
              final s = _symptomsAfter(energyLogs, m, _energyWindow).first;
              return _occurrence(m, s, 'Sluggish');
            }).toList(),
            commonFactors: _extractCommonFactors(symptomaticMeals),
          ),
        );
      }
    });

    return patterns;
  }

  /// 3. Headache Pattern (plus migraine, which previously had no coverage —
  /// both share [BodyPattern.typeHeadache] so no UI mapping changes).
  List<BodyPattern> _detectHeadachePatterns(List<MealLog> meals, List<SymptomLog> symptoms, {required int timeframeDays}) => [
    ..._detectHeadacheLike(meals, symptoms, keywords: const ['headache'], reaction: 'Headache', plural: 'headaches', timeframeDays: timeframeDays),
    ..._detectHeadacheLike(meals, symptoms, keywords: const ['migraine'], reaction: 'Migraine', plural: 'migraines', timeframeDays: timeframeDays),
  ];

  List<BodyPattern> _detectHeadacheLike(
    List<MealLog> meals,
    List<SymptomLog> symptoms, {
    required List<String> keywords,
    required String reaction,
    required String plural,
    required int timeframeDays,
  }) {
    final foodToSymptomaticMeals = <String, List<MealLog>>{};
    final headacheLogs = symptoms.where((s) => keywords.any((k) => s.symptom.toLowerCase().contains(k))).toList();

    for (final meal in meals) {
      if (_symptomsAfter(headacheLogs, meal, _headacheWindow).isNotEmpty) {
        for (final item in meal.items) {
          final key = _foodKey(item);
          if (key.isEmpty) continue;
          if (!foodToSymptomaticMeals.containsKey(key)) {
            foodToSymptomaticMeals[key] = [];
          }
          if (!foodToSymptomaticMeals[key]!.contains(meal)) {
            foodToSymptomaticMeals[key]!.add(meal);
          }
        }
      }
    }

    return foodToSymptomaticMeals.entries.where((e) => e.value.length >= _minFrequency).map((e) {
      final food = e.key;
      final symptomaticMeals = e.value;
      final totalSimilar = meals.where((m) => m.items.any((i) => _foodKey(i) == food)).length;

      return BodyPattern(
        type: BodyPattern.typeHeadache,
        trigger: _capitalize(food),
        reaction: reaction,
        frequency: symptomaticMeals.length,
        confidence: _getConfidence(frequency: symptomaticMeals.length, distinctDays: _distinctDays(symptomaticMeals)),
        description: '${symptomaticMeals.length} logged observations associated $plural with meals containing $food. This is an observed association, not proof of cause.',
        involvedFoods: _involvedFoods(food, symptomaticMeals),
        updatedAt: DateTime.now().toIso8601String(),
        totalSimilarMeals: totalSimilar,
        timeframeDays: timeframeDays,
        evidenceRatio: 0.0,
        positiveCount: symptomaticMeals.length,
        negativeCount: 0,
        occurrences: symptomaticMeals.map((m) {
          final s = _symptomsAfter(headacheLogs, m, _headacheWindow).first;
          return _occurrence(m, s, reaction);
        }).toList(),
        commonFactors: _extractCommonFactors(symptomaticMeals),
      );
    }).toList();
  }

  /// 4. Digestion Pattern
  List<BodyPattern> _detectDigestionPatterns(List<MealLog> meals, List<SymptomLog> symptoms, {required int timeframeDays}) {
    final foodToSymptomaticMeals = <String, List<MealLog>>{};
    final digestiveKeywords = ['gas', 'stomach', 'digestion', 'constipation', 'diarrhea', 'discomfort'];
    final digestionLogs = symptoms.where((s) => digestiveKeywords.any((k) => s.symptom.toLowerCase().contains(k))).toList();

    for (final meal in meals) {
      if (_symptomsAfter(digestionLogs, meal, _digestionWindow).isNotEmpty) {
        for (final item in meal.items) {
          final key = _foodKey(item);
          if (key.isEmpty) continue;
          if (!foodToSymptomaticMeals.containsKey(key)) {
            foodToSymptomaticMeals[key] = [];
          }
          if (!foodToSymptomaticMeals[key]!.contains(meal)) {
            foodToSymptomaticMeals[key]!.add(meal);
          }
        }
      }
    }

    return foodToSymptomaticMeals.entries.where((e) => e.value.length >= _minFrequency).map((e) {
      final food = e.key;
      final symptomaticMeals = e.value;
      final totalSimilar = meals.where((m) => m.items.any((i) => _foodKey(i) == food)).length;

      return BodyPattern(
        type: BodyPattern.typeDigestion,
        trigger: _capitalize(food),
        reaction: 'Digestive Discomfort',
        frequency: symptomaticMeals.length,
        confidence: _getConfidence(frequency: symptomaticMeals.length, distinctDays: _distinctDays(symptomaticMeals)),
        description: '${symptomaticMeals.length} logged observations associated digestive discomfort with meals containing $food. This is an observed association, not proof of cause.',
        involvedFoods: _involvedFoods(food, symptomaticMeals),
        updatedAt: DateTime.now().toIso8601String(),
        totalSimilarMeals: totalSimilar,
        timeframeDays: timeframeDays,
        evidenceRatio: 0.0,
        positiveCount: symptomaticMeals.length,
        negativeCount: 0,
        occurrences: symptomaticMeals.map((m) {
          final s = _symptomsAfter(digestionLogs, m, _digestionWindow).first;
          return _occurrence(m, s, 'Discomfort');
        }).toList(),
        commonFactors: _extractCommonFactors(symptomaticMeals),
      );
    }).toList();
  }

  /// 5. Fullness Pattern
  List<BodyPattern> _detectFullnessPatterns(List<MealLog> meals, List<SymptomLog> symptoms, {required int timeframeDays}) {
    final satedTriggers = <String, List<MealLog>>{};
    final hungryTriggers = <String, List<MealLog>>{};

    final fullnessLogs = symptoms.where((s) {
      final text = (s.symptom + (s.notes ?? '')).toLowerCase();
      return text.contains('full') || text.contains('sati') || text.contains('hungry');
    }).toList();

    for (final meal in meals) {
      // P1-7: nearest reading after the meal (ascending sort), not Firestore's
      // newest-first `.first`.
      final nextSymptom = _symptomsAfter(fullnessLogs, meal, _fullnessWindow);

      if (nextSymptom.isNotEmpty) {
        final log = nextSymptom.first;
        final text = (log.symptom + (log.notes ?? '')).toLowerCase();
        final isFull = text.contains('full') || text.contains('sati');
        final isHungry = text.contains('hungry');

        for (final item in meal.items) {
          final key = _foodKey(item);
          if (key.isEmpty) continue;
          if (isFull) {
            if (!satedTriggers.containsKey(key)) satedTriggers[key] = [];
            if (!satedTriggers[key]!.contains(meal)) {
              satedTriggers[key]!.add(meal);
            }
          }
          if (isHungry) {
            if (!hungryTriggers.containsKey(key)) hungryTriggers[key] = [];
            if (!hungryTriggers[key]!.contains(meal)) {
              hungryTriggers[key]!.add(meal);
            }
          }
        }
      }
    }

    final patterns = <BodyPattern>[];
    satedTriggers.forEach((food, symptomaticMeals) {
      if (symptomaticMeals.length >= _minFrequency) {
        final totalSimilar = meals.where((m) => m.items.any((i) => _foodKey(i) == food)).length;
        patterns.add(
          BodyPattern(
            type: BodyPattern.typeFullness,
            trigger: _capitalize(food),
            reaction: 'Satiety',
            frequency: symptomaticMeals.length,
            confidence: _getConfidence(frequency: symptomaticMeals.length, distinctDays: _distinctDays(symptomaticMeals)),
            description: '${symptomaticMeals.length} logged observations associated satiety with meals containing $food. This is an observed association, not proof of cause.',
            involvedFoods: _involvedFoods(food, symptomaticMeals),
            updatedAt: DateTime.now().toIso8601String(),
            totalSimilarMeals: totalSimilar,
            timeframeDays: timeframeDays,
            evidenceRatio: 0.0,
            positiveCount: symptomaticMeals.length,
            negativeCount: 0,
            occurrences: symptomaticMeals.map((m) {
              final s = _symptomsAfter(fullnessLogs, m, _fullnessWindow).first;
              return _occurrence(m, s, 'Satisfied');
            }).toList(),
            commonFactors: _extractCommonFactors(symptomaticMeals),
          ),
        );
      }
    });

    hungryTriggers.forEach((food, symptomaticMeals) {
      if (symptomaticMeals.length >= _minFrequency) {
        final totalSimilar = meals.where((m) => m.items.any((i) => _foodKey(i) == food)).length;
        patterns.add(
          BodyPattern(
            type: BodyPattern.typeFullness,
            trigger: _capitalize(food),
            reaction: 'Hunger',
            frequency: symptomaticMeals.length,
            confidence: _getConfidence(frequency: symptomaticMeals.length, distinctDays: _distinctDays(symptomaticMeals)),
            description: '${symptomaticMeals.length} logged observations associated hunger with meals containing $food. This is an observed association, not proof of cause.',
            involvedFoods: _involvedFoods(food, symptomaticMeals),
            updatedAt: DateTime.now().toIso8601String(),
            totalSimilarMeals: totalSimilar,
            timeframeDays: timeframeDays,
            evidenceRatio: 0.0,
            positiveCount: symptomaticMeals.length,
            negativeCount: 0,
            occurrences: symptomaticMeals.map((m) {
              final s = _symptomsAfter(fullnessLogs, m, _fullnessWindow).first;
              return _occurrence(m, s, 'Hungry');
            }).toList(),
            commonFactors: _extractCommonFactors(symptomaticMeals),
          ),
        );
      }
    });

    return patterns;
  }

  /// 6. Sleep Pattern
  List<BodyPattern> _detectSleepPatterns(List<MealLog> meals, List<SymptomLog> symptoms, {required int timeframeDays}) {
    final patterns = <BodyPattern>[];
    final sleepLogs = symptoms.where((s) => s.sleep != null).toList();

    final earlyDinnerMeals = <MealLog>[];
    final lateDinnerMeals = <MealLog>[];

    for (final log in sleepLogs) {
      if (log.occurredAt == null || log.occurredAtProvenance != OccurrenceProvenance.user) {
        continue;
      }
      final isGoodSleep = log.sleep!.toLowerCase().contains('good') || log.sleep!.toLowerCase().contains('great');
      final isPoorSleep = log.sleep!.toLowerCase().contains('poor') || log.sleep!.toLowerCase().contains('interrupted');

      final eveningBefore = DateTime(log.eventTime.year, log.eventTime.month, log.eventTime.day).subtract(const Duration(hours: 6));
      final eveningMeals = meals
          .where(
            (m) => m.occurredAt != null && m.occurredAtProvenance == OccurrenceProvenance.user && m.eventTime.isAfter(eveningBefore) && m.eventTime.isBefore(log.eventTime) && m.eventTime.hour >= 18,
          )
          .toList();

      if (eveningMeals.isNotEmpty) {
        // P1-7: latest by EVENT TIME — Firestore returns newest-first, so the
        // old `.last` picked the earliest evening meal. Buckets are now
        // contiguous (early < 20:00, late >= 20:00); the old >= 21 late cutoff
        // silently dropped 20:00–21:00 dinners from both buckets and totals.
        final latestMeal = eveningMeals.reduce((a, b) => a.eventTime.isAfter(b.eventTime) ? a : b);
        if (latestMeal.eventTime.hour < 20 && isGoodSleep) {
          if (!earlyDinnerMeals.contains(latestMeal)) {
            earlyDinnerMeals.add(latestMeal);
          }
        } else if (latestMeal.eventTime.hour >= 20 && isPoorSleep) {
          if (!lateDinnerMeals.contains(latestMeal)) {
            lateDinnerMeals.add(latestMeal);
          }
        }
      }
    }

    if (earlyDinnerMeals.length >= _minFrequency) {
      final totalSimilar = meals.where((m) => m.eventTime.hour >= 18 && m.eventTime.hour < 20).length;
      patterns.add(
        BodyPattern(
          type: BodyPattern.typeSleep,
          trigger: 'Earlier dinners',
          reaction: 'Better Sleep',
          frequency: earlyDinnerMeals.length,
          confidence: _getConfidence(frequency: earlyDinnerMeals.length, distinctDays: _distinctDays(earlyDinnerMeals)),
          description: 'Earlier dinners coincided with better-sleep reports in ${earlyDinnerMeals.length} logged observations.',
          updatedAt: DateTime.now().toIso8601String(),
          totalSimilarMeals: totalSimilar,
          timeframeDays: timeframeDays,
          evidenceRatio: 0.0,
          positiveCount: earlyDinnerMeals.length,
          negativeCount: 0,
          occurrences: earlyDinnerMeals
              .map((m) => PatternOccurrence(date: _formatDate(m.eventTime), mealName: m.items.join(', '), imageUrl: m.photoUrl, reaction: 'Good Sleep', timeAfter: 'Next morning'))
              .toList(),
        ),
      );
    }

    if (lateDinnerMeals.length >= _minFrequency) {
      final totalSimilar = meals.where((m) => m.eventTime.hour >= 20).length;
      patterns.add(
        BodyPattern(
          type: BodyPattern.typeSleep,
          trigger: 'Late night eating',
          reaction: 'Interrupted Sleep',
          frequency: lateDinnerMeals.length,
          confidence: _getConfidence(frequency: lateDinnerMeals.length, distinctDays: _distinctDays(lateDinnerMeals)),
          description: 'Late dinners (after 8:00 PM) coincided with poorer-sleep reports ${lateDinnerMeals.length} times.',
          updatedAt: DateTime.now().toIso8601String(),
          totalSimilarMeals: totalSimilar,
          timeframeDays: timeframeDays,
          evidenceRatio: 0.0,
          positiveCount: lateDinnerMeals.length,
          negativeCount: 0,
          occurrences: lateDinnerMeals
              .map((m) => PatternOccurrence(date: _formatDate(m.eventTime), mealName: m.items.join(', '), imageUrl: m.photoUrl, reaction: 'Poor Sleep', timeAfter: 'Next morning'))
              .toList(),
        ),
      );
    }

    return patterns;
  }

  List<BodyPattern> _detectSymptomPattern({
    required String type,
    required String reaction,
    required List<String> keywords,
    required Duration window,
    required List<MealLog> meals,
    required List<SymptomLog> symptoms,
    required int timeframeDays,
  }) {
    final foodToSymptomaticMeals = <String, List<MealLog>>{};
    final targetLogs = symptoms.where((s) {
      final sym = s.symptom.toLowerCase();
      return keywords.any(sym.contains);
    }).toList();

    if (targetLogs.isEmpty) return const [];

    for (final meal in meals) {
      if (_symptomsAfter(targetLogs, meal, window).isNotEmpty) {
        for (final item in meal.items) {
          final key = _foodKey(item);
          if (key.isEmpty) continue;
          foodToSymptomaticMeals.putIfAbsent(key, () => []);
          if (!foodToSymptomaticMeals[key]!.contains(meal)) {
            foodToSymptomaticMeals[key]!.add(meal);
          }
        }
      }
    }

    return foodToSymptomaticMeals.entries.where((e) => e.value.length >= _minFrequency).map((e) {
      final food = e.key;
      final symptomaticMeals = e.value;
      final totalSimilar = meals.where((m) => m.items.any((i) => _foodKey(i) == food)).length;

      return BodyPattern(
        type: type,
        trigger: _capitalize(food),
        reaction: reaction,
        frequency: symptomaticMeals.length,
        confidence: _getConfidence(frequency: symptomaticMeals.length, distinctDays: _distinctDays(symptomaticMeals)),
        description: '${symptomaticMeals.length} logged observations associated $reaction with meals containing $food. This is an observed association, not proof of cause.',
        involvedFoods: _involvedFoods(food, symptomaticMeals),
        updatedAt: DateTime.now().toIso8601String(),
        totalSimilarMeals: totalSimilar,
        timeframeDays: timeframeDays,
        evidenceRatio: 0.0,
        positiveCount: symptomaticMeals.length,
        negativeCount: 0,
        occurrences: symptomaticMeals.map((m) {
          final s = _symptomsAfter(targetLogs, m, window).first;
          return _occurrence(m, s, reaction);
        }).toList(),
        commonFactors: _extractCommonFactors(symptomaticMeals),
      );
    }).toList();
  }

  List<BodyPattern> _detectCustomUnlistedSymptomPatterns({required List<MealLog> meals, required List<SymptomLog> symptoms, required int timeframeDays}) {
    if (!ExplicitSymptomReportDetector.enableCustomUnlistedSymptomLogging) {
      return const [];
    }
    const knownKeywords = [
      'bloat',
      'energy',
      'energetic',
      'tired',
      'fatigue',
      'sluggish',
      'drained',
      'headache',
      'migraine',
      'gas',
      'stomach',
      'digestion',
      'constipation',
      'diarrhea',
      'discomfort',
      'fullness',
      'satiety',
      'sleep',
      'acne',
      'breakout',
      'skin',
      'cramp',
      'pms',
      'premenstrual',
      'nausea',
      'vomit',
      'acid reflux',
      'reflux',
      'heartburn',
      'brain fog',
      'foggy',
      'craving',
      'crav',
    ];

    final customSymptoms = symptoms.where((s) {
      final sym = s.symptom.toLowerCase().trim();
      if (sym.isEmpty) return false;
      return !knownKeywords.any(sym.contains);
    }).toList();

    if (customSymptoms.isEmpty) return const [];

    final groupedBySymptom = <String, List<SymptomLog>>{};
    for (final s in customSymptoms) {
      final key = s.symptom.trim();
      groupedBySymptom.putIfAbsent(key, () => []).add(s);
    }

    final patterns = <BodyPattern>[];

    for (final entry in groupedBySymptom.entries) {
      final symptomName = entry.key;
      final targetLogs = entry.value;
      final type = symptomName.toLowerCase().replaceAll(RegExp('[^a-z0-9]+'), '_');

      patterns.addAll(
        _detectSymptomPattern(
          type: type,
          reaction: _capitalize(symptomName),
          keywords: [symptomName.toLowerCase()],
          window: _digestionWindow,
          meals: meals,
          symptoms: targetLogs,
          timeframeDays: timeframeDays,
        ),
      );
    }

    return patterns;
  }

  Future<void> _savePatterns(List<BodyPattern> patterns) async {
    try {
      await _insightFirestoreService!.savePatternData(patterns);
      AppLogger.insights('Synced ${patterns.length} patterns to Firestore');
    } catch (e) {
      AppLogger.error('PatternEngine: Sync failed', error: e);
    }
  }
}

extension ScanResultToMealLog on ScanResult {
  MealLog toMealLog() {
    final itemNames = <String>[];
    if (productName.isNotEmpty && productName.toLowerCase() != 'food' && productName.toLowerCase() != 'meal' && productName.toLowerCase() != 'scanned item') {
      itemNames.add(productName);
    }
    for (final ing in ingredients) {
      if (ing.name.isNotEmpty && !itemNames.contains(ing.name)) {
        itemNames.add(ing.name);
      }
    }
    if (itemNames.isEmpty && productName.isNotEmpty) {
      itemNames.add(productName);
    }
    return MealLog(
      firestoreId: scanId == null ? null : '${scanId}_meal',
      journalEntryId: scanId == null ? null : '${scanId}_meal',
      scanId: scanId,
      chatMessageId: chatMessageId,
      items: itemNames,
      notes: impact,
      photoUrl: displayImageUrl,
      source: source ?? 'scan',
      mealType: 'scan',
      createdAt: createdAt,
    );
  }
}
