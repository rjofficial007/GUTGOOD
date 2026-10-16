import 'dart:convert';

import 'package:gutgood/core/ai/protocol/ai_constants.dart';
import 'package:gutgood/core/models/models.dart';
import 'package:gutgood/core/utils/logger_service.dart';
import 'package:gutgood/core/utils/model_utils.dart';
import 'package:gutgood/features/chat/domain/repositories/chat_repository.dart';
import 'package:gutgood/features/insights/domain/repositories/insight_repository.dart';
import 'package:gutgood/features/insights/domain/services/better_food_swaps_prompt.dart';
import 'package:gutgood/features/insights/domain/utils/negative_food_evidence.dart';
import 'package:gutgood/infrastructure/firebase/firestore/auth_firestore_service.dart';
import 'package:gutgood/infrastructure/firebase/firestore/swap_recommendation_firestore_service.dart';

/// Retrieves and generates cached alternatives for foods in the user's meal log.
class GetBetterFoodSwapsUseCase {
  GetBetterFoodSwapsUseCase({
    required InsightRepository insightRepository,
    required ChatRepository chatRepository,
    required AuthFirestoreService authFirestoreService,
    required SwapRecommendationFirestoreService swapCache,
  }) : _insightRepository = insightRepository,
       _chatRepository = chatRepository,
       _authFirestoreService = authFirestoreService,
       _swapCache = swapCache;

  final InsightRepository _insightRepository;
  final ChatRepository _chatRepository;
  final AuthFirestoreService _authFirestoreService;
  final SwapRecommendationFirestoreService _swapCache;

  Future<List<FoodSwap>> execute(
    AIInsight insight, {
    Iterable<BodyPattern> patterns = const [],
  }) async {
    final negativeSignals = NegativeFoodEvidence.collect(
      insight,
      additionalPatterns: patterns,
    );
    if (negativeSignals.isEmpty) return const [];

    final savedSwaps = insight.foodSwaps.where((swap) {
      final sourceName = swap.source.name;
      final signal = negativeSignals[NegativeFoodEvidence.normalize(sourceName)];
      return signal != null &&
          _usableAlternatives(swap.alternatives, sourceName).isNotEmpty;
    }).toList();
    if (savedSwaps.isNotEmpty) return savedSwaps;

    final now = DateTime.now();
    final recentStart = now.subtract(const Duration(days: 30));
    final recentData = await Future.wait<dynamic>([
      _insightRepository.getRecentMeals(recentStart),
      _insightRepository.getRecentScans(recentStart).catchError((error) {
        AppLogger.firestore('Could not load consumed scans for food swaps', error: error);
        return <ScanResult>[];
      }),
    ]);
    final meals = recentData[0] as List<MealLog>;
    final scans = recentData[1] as List<ScanResult>;
    final candidates = _loggedFoods(meals, scans, now)
        .where((food) => negativeSignals.containsKey(
          NegativeFoodEvidence.normalize(food.name),
        ))
        .map((food) => food.withNegativeSignal(
          negativeSignals[NegativeFoodEvidence.normalize(food.name)]!,
        ))
        .toList()
      ..sort((a, b) {
        final evidenceOrder = b.negativeImpactCount.compareTo(
          a.negativeImpactCount,
        );
        if (evidenceOrder != 0) return evidenceOrder;
        final frequencyOrder = b.count.compareTo(a.count);
        return frequencyOrder != 0
            ? frequencyOrder
            : b.lastLoggedAt.compareTo(a.lastLoggedAt);
      });
    final prioritizedCandidates = candidates.take(2).toList();
    if (prioritizedCandidates.isEmpty) return const [];

    UserProfile? profile;
    try {
      profile = await _authFirestoreService.getUserMetadata();
    } catch (error) {
      AppLogger.warning('Could not load preferences for food swaps: $error');
    }

    final swaps = <FoodSwap>[];
    for (final candidate in prioritizedCandidates) {
      try {
        final alternatives = await _getAlternatives(candidate, profile);
        if (alternatives.isEmpty) continue;
        swaps.add(
          FoodSwap(
            id: 'food_alt_insight_${_foodKey(candidate.name)}',
            source: SwapSource(
              foodId: candidate.name,
              name: candidate.name,
              imageUrl: candidate.imageUrl,
            ),
            alternatives: alternatives,
          ),
        );
      } catch (error, stackTrace) {
        AppLogger.ai(
          'Could not get a food swap for ${candidate.name}',
          error: error,
          stackTrace: stackTrace,
        );
      }
    }
    return swaps;
  }

  Future<List<SwapAlternative>> _getAlternatives(
    _LoggedFood candidate,
    UserProfile? profile,
  ) async {
    final sourceName = candidate.name;
    final savedAlternatives = _usableAlternatives(
      candidate.savedAlternatives,
      sourceName,
    );
    if (savedAlternatives.isNotEmpty) return savedAlternatives;

    final requestContext = <String, Object?>{
      'food': sourceName,
      'source_name_parts': _sourceFoodItems(sourceName),
      if (profile?.goals.isNotEmpty == true) 'user_goals': profile!.goals,
      if (profile?.sensitivities.isNotEmpty == true)
        'user_sensitivities': profile!.sensitivities,
      if (profile?.lifestyle.isNotEmpty == true)
        'user_lifestyle': profile!.lifestyle,
      if (candidate.negativeImpactContext.isNotEmpty)
        'logged_negative_association': candidate.negativeImpactContext,
      if (candidate.negativeImpactCount > 0)
        'matching_observations': candidate.negativeImpactCount,
    };
    final cached = await _swapCache.getCachedSwaps(
      sourceFoodName: sourceName,
      requestContext: requestContext,
      promptVersion: AiVersions.swapPromptVersion,
    );
    final cachedAlternatives = _usableAlternatives(cached ?? const [], sourceName);
    if (cachedAlternatives.isNotEmpty) return cachedAlternatives;

    final response = StringBuffer();
    await for (final chunk in _chatRepository.sendMessageStream(
      systemInstruction: BetterFoodSwapsPrompt.instruction,
      history: const [],
      userText: ModelUtils.safeJsonEncode(requestContext),
      intent: 'meal_swaps',
      promptVersion: AiVersions.swapPromptVersion,
    )) {
      response.write(chunk);
    }
    if (_chatRepository.lastResponseTruncated) {
      throw const FormatException('The food swap response was incomplete.');
    }

    final json = ModelUtils.extractJson(response.toString(), isArray: true);
    if (json == null) {
      throw const FormatException('The food swap response was not valid JSON.');
    }
    final decoded = jsonDecode(json);
    if (decoded is! List) {
      throw const FormatException('The food swap response was not a list.');
    }
    final alternatives = _usableAlternatives(
      decoded
          .whereType<Map>()
          .map(Map<String, dynamic>.from)
          .map(_normalizeAlternativePayload)
          .where(_hasCompletePayload)
          .map(SwapAlternative.fromMap),
      sourceName,
    );
    if (alternatives.isEmpty) {
      throw const FormatException('No complete food alternatives were returned.');
    }

    await _swapCache.saveSwaps(
      sourceFoodName: sourceName,
      requestContext: requestContext,
      promptVersion: AiVersions.swapPromptVersion,
      alternatives: alternatives,
    );
    return alternatives;
  }

  List<_LoggedFood> _loggedFoods(
    List<MealLog> meals,
    List<ScanResult> scans,
    DateTime now,
  ) {
    final byName = <String, _LoggedFood>{};
    for (final meal in meals) {
      if (meal.consumptionConfirmed == false ||
          meal.createdAt.isAfter(now) ||
          meal.eventTime.isAfter(now)) {
        continue;
      }
      final itemNames = meal.items
          .map((item) => item.trim())
          .where((item) => item.isNotEmpty)
          .toList();
      final sourceNames = <String>{
        ...itemNames,
        if (itemNames.length > 1) itemNames.join(', '),
      };
      for (final name in sourceNames) {
        final key = _foodKey(name);
        if (!_isFoodName(key)) continue;
        final previous = byName[key];
        byName[key] = _LoggedFood(
          name: previous?.name ?? name,
          count: (previous?.count ?? 0) + 1,
          lastLoggedAt: previous == null || meal.eventTime.isAfter(previous.lastLoggedAt)
              ? meal.eventTime
              : previous.lastLoggedAt,
          imageUrl: meal.photoUrl?.trim().isNotEmpty == true
              ? meal.photoUrl!.trim()
              : previous?.imageUrl,
        );
      }
    }
    for (final scan in scans) {
      if (scan.consumed != true || scan.createdAt.isAfter(now)) continue;
      final name = scan.productName.trim();
      final key = _foodKey(name);
      if (!_isFoodName(key)) continue;
      final previous = byName[key];
      byName[key] = _LoggedFood(
        name: previous?.name ?? name,
        count: (previous?.count ?? 0) + 1,
        lastLoggedAt: previous == null || scan.createdAt.isAfter(previous.lastLoggedAt)
            ? scan.createdAt
            : previous.lastLoggedAt,
        imageUrl: scan.userImageUrl?.trim().isNotEmpty == true
            ? scan.userImageUrl!.trim()
            : (scan.imageUrl?.trim().isNotEmpty == true
                  ? scan.imageUrl!.trim()
                  : previous?.imageUrl),
        savedAlternatives: [
          ...?previous?.savedAlternatives,
          ...?scan.effectiveFoodSwap?.alternatives,
        ],
      );
    }
    final result = byName.values.toList()
      ..sort((a, b) {
        final byCount = b.count.compareTo(a.count);
        return byCount != 0 ? byCount : b.lastLoggedAt.compareTo(a.lastLoggedAt);
      });
    return result;
  }

  Map<String, dynamic> _normalizeAlternativePayload(
    Map<String, dynamic> item,
  ) {
    final whyBetter = item['whyBetterOption']?.toString().trim();
    if (whyBetter?.isNotEmpty == true) return item;

    final legacyWhyBetter = item['whyBetter']?.toString().trim();
    final reason = item['reason']?.toString().trim();
    final fallback = legacyWhyBetter?.isNotEmpty == true
        ? legacyWhyBetter
        : reason;
    if (fallback?.isNotEmpty != true) return item;

    return {...item, 'whyBetterOption': fallback};
  }

  List<SwapAlternative> _usableAlternatives(
    Iterable<SwapAlternative> candidates,
    String sourceName,
  ) {
    final sourceKey = _foodKey(sourceName);
    final replacementTargets = _sourceFoodItems(sourceName).map(_foodKey).toSet()
      ..add(sourceKey);
    final seen = <String>{};
    return candidates.where((alternative) {
      final nameKey = _foodKey(alternative.name);
      final replacesKey = _foodKey(alternative.replaces ?? '');
      return nameKey.isNotEmpty &&
          nameKey != sourceKey &&
          seen.add(nameKey) &&
          alternative.reason?.trim().isNotEmpty == true &&
          replacementTargets.contains(replacesKey) &&
          alternative.imageKeyword?.trim().isNotEmpty == true &&
          alternative.tag?.trim().isNotEmpty == true &&
          alternative.category.trim().isNotEmpty;
    }).take(4).toList();
  }

  bool _hasCompletePayload(Map<String, dynamic> item) {
    const requiredKeys = {
      'foodId',
      'name',
      'replaces',
      'reason',
      'category',
      'tag',
      'imageKeyword',
      'imageUrl',
      'barcode',
      'nutriscore',
      'impactLevel',
      'benefitTags',
      'structuredBenefits',
      'whyBetterOption',
      'nutrition',
    };
    const nutritionKeys = {
      'calories',
      'protein',
      'totalFat',
      'carbohydrates',
      'fiber',
      'sugars',
      'saturatedFat',
      'sodium',
      'servingSize',
      'basis',
    };
    const requiredText = [
      'foodId',
      'name',
      'replaces',
      'reason',
      'category',
      'tag',
      'imageKeyword',
      'impactLevel',
      'whyBetterOption',
    ];
    if (!item.keys.toSet().containsAll(requiredKeys) ||
        requiredText.any((key) => item[key]?.toString().trim().isNotEmpty != true) ||
        item['benefitTags'] is! List ||
        (item['benefitTags'] as List).length < 3 ||
        item['structuredBenefits'] is! List ||
        (item['structuredBenefits'] as List).length < 3 ||
        item['nutrition'] is! Map) {
      return false;
    }
    final nutrition = Map<String, dynamic>.from(item['nutrition'] as Map);
    if (!nutrition.keys.toSet().containsAll(nutritionKeys) ||
        nutritionKeys.any((key) => nutrition[key] == null || nutrition[key].toString().trim().isEmpty)) {
      return false;
    }
    final benefits = item['structuredBenefits'] as List;
    return benefits.take(3).every((benefit) =>
        benefit is Map &&
        ['title', 'description', 'icon'].every(
          (key) => benefit[key]?.toString().trim().isNotEmpty == true,
        ));
  }

  List<String> _sourceFoodItems(String sourceName) => sourceName
      .split(',')
      .map((food) => food.trim())
      .where((food) => food.isNotEmpty)
      .toList();

  String _foodKey(String value) => value
      .toLowerCase()
      .replaceAll(RegExp('[^a-z0-9]+'), ' ')
      .trim();

  bool _isFoodName(String key) => key.isNotEmpty &&
      !const {
        'food',
        'meal',
        'dish',
        'breakfast',
        'lunch',
        'dinner',
        'snack',
        'string',
        'null',
        'undefined',
      }.contains(key);
}

class _LoggedFood {
  const _LoggedFood({
    required this.name,
    required this.count,
    required this.lastLoggedAt,
    this.imageUrl,
    this.savedAlternatives = const [],
    this.negativeImpactContext = '',
    this.negativeImpactCount = 0,
  });

  final String name;
  final int count;
  final DateTime lastLoggedAt;
  final String? imageUrl;
  final List<SwapAlternative> savedAlternatives;
  final String negativeImpactContext;
  final int negativeImpactCount;

  _LoggedFood withNegativeSignal(NegativeFoodSignal signal) => _LoggedFood(
    name: name,
    count: count,
    lastLoggedAt: lastLoggedAt,
    imageUrl: imageUrl ?? signal.imageUrl,
    savedAlternatives: savedAlternatives,
    negativeImpactContext: signal.context,
    negativeImpactCount: signal.occurrenceCount,
  );
}
