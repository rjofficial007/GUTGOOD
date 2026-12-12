import 'dart:async';
import 'dart:collection';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:gutgood/core/ai/client/ai_exceptions.dart';
import 'package:gutgood/core/ai/prompts/ai_personalization_context.dart';
import 'package:gutgood/core/ai/prompts/prompt_catalog.dart';
import 'package:gutgood/core/ai/protocol/ai_constants.dart';
import 'package:gutgood/core/models/models.dart';
import 'package:gutgood/core/utils/logger_service.dart';
import 'package:gutgood/core/utils/model_utils.dart';
import 'package:gutgood/core/utils/network_error_classifier.dart';
import 'package:gutgood/features/chat/domain/repositories/chat_repository.dart';
import 'package:gutgood/features/insights/domain/repositories/insight_repository.dart';
import 'package:gutgood/features/insights/domain/services/better_food_swaps_prompt.dart';
import 'package:gutgood/features/insights/domain/utils/negative_food_evidence.dart';
import 'package:gutgood/infrastructure/firebase/firestore/auth_firestore_service.dart';
import 'package:gutgood/infrastructure/firebase/firestore/swap_recommendation_firestore_service.dart';

class BetterFoodSwapsQuotaExceededException extends AiQuotaExceededException {
  BetterFoodSwapsQuotaExceededException({required this.partialRecommendations, required super.message}) : super(type: 'system');

  final List<FoodSwap> partialRecommendations;
}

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

  /// Toggle to control whether swaps generated in the chat screen and scan results
  /// are reused directly in the insights screen instead of generating new ones via AI.
  static bool reuseChatSwaps = true;

  static const Duration _memoryCacheTtl = Duration(minutes: 5);
  static const int _memoryCacheMaxEntries = 24;
  static final LinkedHashMap<String, _MemorySwapCacheEntry> _memoryCache = LinkedHashMap();
  static final Map<String, Future<List<SwapAlternative>>> _inFlight = {};

  Future<List<FoodSwap>> execute(AIInsight? insight, {Iterable<BodyPattern> patterns = const []}) async {
    final savedSwaps = (insight?.foodSwaps ?? const <FoodSwap>[])
        .map((swap) {
          final alternatives = _usableAlternatives(swap.alternatives, swap.source.name);
          return FoodSwap(id: swap.id, source: swap.source, alternatives: alternatives, relatedPatternId: swap.relatedPatternId);
        })
        .where((swap) => swap.alternatives.isNotEmpty)
        .toList();
    UserProfile? profile;
    var profileLoaded = false;
    if (savedSwaps.isNotEmpty) {
      profile = await _loadProfile();
      profileLoaded = true;
      // Saved recommendations have no profile-context fingerprint. Reuse them
      // only when the user has no active personalization preferences.
      if (!_hasActivePersonalization(profile)) return savedSwaps;
    }

    final negativeSignals = NegativeFoodEvidence.collect(insight, additionalPatterns: patterns);

    final now = DateTime.now();
    final recentStart = now.subtract(const Duration(days: 30));
    final recentData = await Future.wait<dynamic>([
      _insightRepository.getRecentMeals(recentStart),
      _insightRepository.getRecentScans(recentStart).catchError((error) {
        if (isOfflineError(error)) {
          AppLogger.network('Could not load consumed scans for food swaps (offline)');
        } else {
          AppLogger.firestore('Could not load consumed scans for food swaps', error: error);
        }
        return <ScanResult>[];
      }),
      if (profileLoaded) Future<UserProfile?>.value(profile) else _loadProfile(),
      if (reuseChatSwaps)
        _chatRepository.getRecentMessages(since: recentStart, limit: 50).catchError((error) {
          if (isOfflineError(error)) {
            AppLogger.network('Could not load recent chat messages for food swaps (offline)');
          } else {
            AppLogger.firestore('Could not load recent chat messages for food swaps', error: error);
          }
          return <ChatMessage>[];
        })
      else
        Future<List<ChatMessage>>.value(const []),
    ]);
    final meals = recentData[0] as List<MealLog>;
    final scans = recentData[1] as List<ScanResult>;
    profile = recentData[2] as UserProfile?;
    final chatMessages = recentData[3] as List<ChatMessage>;

    final chatSwapsMap = reuseChatSwaps ? _extractSwapsFromChatAndScans(chatMessages, scans) : const <String, List<SwapAlternative>>{};

    final allLogged = _loggedFoods(meals, scans, now);
    final candidates =
        allLogged
            .where((food) {
              final key = _foodKey(_cleanFoodName(food.name));
              final hasExistingSwaps = (reuseChatSwaps && (chatSwapsMap.containsKey(key) || chatSwapsMap.containsKey(_foodKey(food.name)))) || food.savedAlternatives.isNotEmpty;
              return hasExistingSwaps || negativeSignals.containsKey(NegativeFoodEvidence.normalize(food.name)) || _needsSwapRecommendation(food, profile, scans);
            })
            .map((food) => negativeSignals.containsKey(NegativeFoodEvidence.normalize(food.name)) ? food.withNegativeSignal(negativeSignals[NegativeFoodEvidence.normalize(food.name)]!) : food)
            .toList()
          ..sort((a, b) {
            final recencyOrder = b.lastLoggedAt.compareTo(a.lastLoggedAt);
            if (recencyOrder != 0) return recencyOrder;
            final evidenceOrder = b.negativeImpactCount.compareTo(a.negativeImpactCount);
            if (evidenceOrder != 0) return evidenceOrder;
            return b.count.compareTo(a.count);
          });

    // Filter candidates so each scanned food item represents 1 distinct meal swap
    final prioritizedCandidates = <_LoggedFood>[];
    final seenBaseKeys = <String>{};

    for (final candidate in candidates) {
      final baseKey = _foodKey(_cleanFoodName(candidate.name));
      if (baseKey.isEmpty) continue;
      if (seenBaseKeys.add(baseKey)) {
        prioritizedCandidates.add(candidate);
      }
    }

    if (prioritizedCandidates.isEmpty) {
      return _hasActivePersonalization(profile) ? const [] : savedSwaps;
    }

    final swaps = <FoodSwap>[];
    final usedTargetNames = <String>{};

    for (final candidate in prioritizedCandidates) {
      try {
        // ChatRepository exposes truncation through mutable last-response
        // state. Keep model streams serial so each result is checked against
        // its own completion metadata.
        final alternatives = await _getAlternatives(candidate, profile, chatSwapsMap: chatSwapsMap);
        final filteredAlts = alternatives.where((alt) {
          final targetKey = _foodKey(alt.name.split(',').first.split(' with ').first);
          return targetKey.isNotEmpty && !usedTargetNames.contains(targetKey);
        }).toList();

        final chosenAlts = filteredAlts.isNotEmpty ? filteredAlts : alternatives;
        if (chosenAlts.isEmpty) continue;

        for (final alt in chosenAlts) {
          final targetKey = _foodKey(alt.name.split(',').first.split(' with ').first);
          if (targetKey.isNotEmpty) usedTargetNames.add(targetKey);
        }

        swaps.add(
          FoodSwap(
            id: 'food_alt_insight_${_foodKey(candidate.name)}',
            source: SwapSource(foodId: candidate.name, name: candidate.name, imageUrl: candidate.imageUrl, isComponent: candidate.isComponent),
            alternatives: chosenAlts,
          ),
        );
      } catch (error, stackTrace) {
        if (error is AiQuotaExceededException) {
          throw BetterFoodSwapsQuotaExceededException(partialRecommendations: List.unmodifiable(swaps), message: error.message);
        }
        AppLogger.ai('Could not get a food swap for ${candidate.name}', error: error, stackTrace: stackTrace);
      }
    }
    return swaps;
  }

  Map<String, List<SwapAlternative>> _extractSwapsFromChatAndScans(List<ChatMessage> messages, List<ScanResult> scans) {
    final map = <String, List<SwapAlternative>>{};

    void addSwapsForFood(String foodName, Iterable<ProductSwap> swaps) {
      final cleanName = _cleanFoodName(foodName);
      final key = _foodKey(cleanName);
      if (key.isEmpty) return;

      final alternatives = swaps.map((swap) => swap.toAlternative()).toList();
      if (alternatives.isNotEmpty) {
        map[key] = [...?map[key], ...alternatives];
      }
    }

    for (final scan in scans) {
      if (scan.swaps.isNotEmpty) {
        addSwapsForFood(scan.productName, scan.swaps);
      }
    }

    for (final message in messages) {
      final swaps = message.swapData ?? message.scanData?.swaps ?? message.analysisResult?.swaps;
      if (swaps != null && swaps.isNotEmpty) {
        final sourceFoodName =
            message.scanData?.productName ??
            message.analysisResult?.scan?.productName ??
            (message.mealLogs.isNotEmpty ? message.mealLogs.first.items.firstOrNull : null) ??
            message.foodMentions.firstOrNull ??
            message.text;

        if (sourceFoodName.trim().isNotEmpty) {
          addSwapsForFood(sourceFoodName, swaps);
        }
      }
    }

    return map;
  }

  Future<List<SwapAlternative>> _getAlternatives(_LoggedFood candidate, UserProfile? profile, {Map<String, List<SwapAlternative>> chatSwapsMap = const {}}) async {
    final sourceName = _cleanFoodName(candidate.name);
    final sourceKey = _foodKey(sourceName);
    final savedAlternatives = _usableAlternatives(candidate.savedAlternatives, sourceName);

    if (reuseChatSwaps) {
      if (savedAlternatives.isNotEmpty) return savedAlternatives;

      final chatAlts = chatSwapsMap[sourceKey] ?? chatSwapsMap[_foodKey(candidate.name)];
      if (chatAlts != null && chatAlts.isNotEmpty) {
        final usableChatAlts = _usableAlternatives(chatAlts, sourceName);
        if (usableChatAlts.isNotEmpty) return usableChatAlts;
      }
    } else {
      if (!_hasActivePersonalization(profile) && savedAlternatives.isNotEmpty) {
        return savedAlternatives;
      }
    }

    final requestContext = SwapRequestContext(
      sourceFood: sourceName,
      personalization: AiPersonalizationContext(
        goals: profile?.goals ?? const [],
        sensitivities: profile?.sensitivities ?? const [],
        lifestyle: profile?.lifestyle ?? const [],
        cyclePhase: profile?.cyclePhase,
        cycleSyncEnabled: profile?.cycleSyncEnabled ?? false,
        aiPreferences: profile?.aiPrefs,
      ).toCacheMap(use: AiPersonalizationUse.recommendation),
    );
    final uid = profile?.uid.trim();
    final memoryKey = uid == null || uid.isEmpty
        ? null
        : sha256.convert(utf8.encode(jsonEncode({'uid': uid, 'source': sourceName, 'context': requestContext.toMap(), 'promptVersion': AiVersions.swapPromptVersion}))).toString();

    if (memoryKey != null) {
      _pruneMemoryCache(DateTime.now());
      final cached = _memoryCache.remove(memoryKey);
      if (cached != null && cached.expiresAt.isAfter(DateTime.now())) {
        _memoryCache[memoryKey] = cached;
        return cached.alternatives;
      }
      final existingRequest = _inFlight[memoryKey];
      if (existingRequest != null) return existingRequest;
    }

    Future<List<SwapAlternative>> loadAlternatives() async {
      final cached = await _swapCache.getCachedSwaps(sourceFoodName: sourceName, requestContext: requestContext, promptVersion: AiVersions.swapPromptVersion);
      final cachedAlternatives = _usableAlternatives(cached ?? const [], sourceName);
      if (cachedAlternatives.isNotEmpty) return cachedAlternatives;

      final clientProfileBlock = Prompts.buildClientProfileBlock(
        displayName: profile?.displayName,
        goals: profile?.goals,
        sensitivities: profile?.sensitivities,
        lifestyle: profile?.lifestyle,
        cycleSyncEnabled: profile?.cycleSyncEnabled ?? false,
        cyclePhase: profile?.cyclePhase,
        aiPreferences: profile?.aiPrefs,
        gutScore: profile?.gutScore,
        streak: profile?.streak,
      );
      final systemInstruction = clientProfileBlock.isNotEmpty
          ? '${BetterFoodSwapsPrompt.instruction}\n\n=================== ACTIVE USER & TURN CONTEXT ===================\n\n$clientProfileBlock'
          : BetterFoodSwapsPrompt.instruction;

      final response = StringBuffer();
      final promptContext = requestContext.toPromptMap();
      await for (final chunk in _chatRepository.sendMessageStream(
        systemInstruction: systemInstruction,
        history: const [],
        userText: ModelUtils.safeJsonEncode(promptContext),
        intent: 'meal_swaps',
        usageType: 'system',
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
        decoded.whereType<Map>().map(Map<String, dynamic>.from).map(_normalizeAlternativePayload).where(_hasCompletePayload).map(SwapAlternative.fromMap),
        sourceName,
      );

      await _swapCache.saveSwaps(sourceFoodName: sourceName, requestContext: requestContext, promptVersion: AiVersions.swapPromptVersion, alternatives: alternatives);
      return alternatives;
    }

    if (memoryKey == null) return loadAlternatives();
    final request = loadAlternatives();
    unawaited(request);
    _inFlight[memoryKey] = request;
    try {
      final alternatives = await request;
      _memoryCache[memoryKey] = _MemorySwapCacheEntry(alternatives: alternatives, expiresAt: DateTime.now().add(_memoryCacheTtl));
      _pruneMemoryCache(DateTime.now());
      return alternatives;
    } finally {
      if (identical(_inFlight[memoryKey], request)) {
        _inFlight.remove(memoryKey)?.ignore();
      }
    }
  }

  Future<UserProfile?> _loadProfile() => _authFirestoreService.getUserMetadata().catchError((error) {
    AppLogger.warning('Could not load preferences for food swaps: $error');
    return null;
  });

  String? _activeCyclePhase(UserProfile? profile) {
    if (profile?.cycleSyncEnabled != true) return null;
    final phase = profile?.cyclePhase?.trim();
    return phase == null || phase.isEmpty ? null : phase;
  }

  bool _hasActivePersonalization(UserProfile? profile) =>
      profile != null &&
      (profile.goals.any((value) => value.trim().isNotEmpty) ||
          profile.sensitivities.any((value) => value.trim().isNotEmpty) ||
          profile.lifestyle.any((value) => value.trim().isNotEmpty) ||
          _activeCyclePhase(profile) != null);

  static final _sensitivityFoodMatchers = <String, RegExp>{
    'dairy': RegExp(
      r'\b(?<!dairy-)(?<!non-)(?<!dairy-free\s)(?<!coconut\s)(?<!almond\s)(?<!oat\s)(?<!soy\s)(?<!cashew\s)(?<!rice\s)(?<!hemp\s)(?<!nice\s)(?<!vegan\s)(?<!plant-based\s)(?:dairy|milk|cheese|yogurt|yoghurt|butter|cream|whey|casein|ghee|custard)\b',
      caseSensitive: false,
    ),
    'eggs': RegExp(r'\b(?<!egg-)(?<!no-)(?<!vegan\s)(?<!eggless\s)(?:eggs?|egg\s+yolks?|egg\s+whites?|mayonnaise|mayo|meringue)\b', caseSensitive: false),
    'gluten': RegExp(
      r'\b(?<!gluten-)(?<!wheat-)(?<!grain-)(?:wheat(?:\s+flour)?|barley|rye|seitan|semolina|spelt|farro|bulgur|couscous|malted?\s+barley|malt\s+extract|contains?\s+gluten|gluten[- ]containing|pizza|crust|bread|pasta)\b',
      caseSensitive: false,
    ),
    'peanuts': RegExp(r'\b(?<!peanut-)(?<!no-)(?:peanuts?|groundnuts?|peanut\s+butter|peanut\s+oil)\b', caseSensitive: false),
    'tree nuts': RegExp(r'\b(?<!nut-)(?<!tree-nut-)(?<!no-)(?:tree\s+nuts?|almonds?|walnuts?|cashews?|pistachios?|hazelnuts?|pecans?|macadamias?|pine\s+nuts?)\b', caseSensitive: false),
    'seed oils': RegExp(r'\b(?<!seed-oil-)(?<!no-)(?:seed\s+oils?|canola\s+oil|sunflower\s+oil|sesame\s+oil|soybean\s+oil|vegetable\s+oil|corn\s+oil|cottonseed\s+oil)\b', caseSensitive: false),
    'sesame': RegExp(r'\b(?<!sesame-)(?<!no-)(?:sesame(?:\s+seeds?)?|tahini|sesame\s+oil)\b', caseSensitive: false),
    'shellfish': RegExp(r'\b(?<!shellfish-)(?<!no-)(?:shellfish|shrimps?|prawns?|crabs?|lobsters?|mussels?|oysters?|scallops?)\b', caseSensitive: false),
    'fish': RegExp(r'\b(?<!fish-)(?<!no-)(?:fish|salmons?|tunas?|cods?|anchovies|sardines?|trouts?|mackerels?)\b', caseSensitive: false),
    'soy': RegExp(r'\b(?<!soy-)(?<!soya-)(?<!no-)(?:soy|soya|tofu|edamame|tempeh|soy\s+sauce|soy\s+lecithin)\b', caseSensitive: false),
    'spicy foods': RegExp(r'\b(?<!chili-)(?<!mild-)(?<!non-spicy\s)(?:chili|chilli|chile|hot\s+sauce|cayenne|jalapeño|jalapeno|habanero|sriracha)\b', caseSensitive: false),
    'sugar': RegExp(r'\b(?<!sugar-)(?<!zero-)(?<!no-added-)(?<!low-)(?:added\s+sugar|sugary|sweetened|syrup|corn\s+syrup|candy|sugared)\b', caseSensitive: false),
    'artificial dyes': RegExp(r'\b(?<!dye-)(?<!no-)(?:artificial\s+dyes?|food\s+dyes?|artificial\s+colou?rs?|artificial\s+colors?)\b', caseSensitive: false),
    'fast food': RegExp(r'\b(?<!fast-food-)(?:fast\s+food|drive[- ]through|deep[- ]fried)\b', caseSensitive: false),
  };

  bool _needsSwapRecommendation(_LoggedFood candidate, UserProfile? profile, List<ScanResult> recentScans) {
    // 1. Always include foods linked to a logged negative symptom/impact
    if (candidate.negativeImpactCount > 0) return true;

    final userSensitivities = profile?.sensitivities ?? const [];
    final cleanName = candidate.name.toLowerCase();

    // 2. Check user sensitivity match against candidate food name
    for (final sensitivity in userSensitivities) {
      final s = sensitivity.trim().toLowerCase();
      if (s.isEmpty) continue;
      final matcher = _sensitivityFoodMatchers[s];
      if (matcher != null && matcher.hasMatch(cleanName)) return true;
    }

    // 3. Check matching scan for allergens, NOVA classification, or sensitivities
    final candidateKey = _foodKey(_cleanFoodName(candidate.name));
    final matchingScan = recentScans.where((scan) {
      final nameKey = _foodKey(_cleanFoodName(scan.productName));
      return nameKey.isNotEmpty && (nameKey == candidateKey || candidateKey.contains(nameKey) || nameKey.contains(candidateKey));
    }).firstOrNull;

    if (matchingScan != null) {
      // Check scan allergens field
      final scanAllergens = matchingScan.allergens?.trim().toLowerCase() ?? '';
      if (scanAllergens.isNotEmpty) {
        if (userSensitivities.isEmpty) return true;
        for (final sensitivity in userSensitivities) {
          final s = sensitivity.trim().toLowerCase();
          if (s.isNotEmpty && scanAllergens.contains(s)) return true;
        }
      }

      // Check ultra-processed foods
      if (matchingScan.effectiveNovaGroup == NovaGroup.ultraProcessed || matchingScan.novaGroup == '4') return true;
    }

    // 4. Default: Wholesome meals without sensitivity/allergen conflict or symptoms do not need swaps
    return false;
  }

  static void _pruneMemoryCache(DateTime now) {
    _memoryCache.removeWhere((_, entry) => !entry.expiresAt.isAfter(now));
    while (_memoryCache.length > _memoryCacheMaxEntries) {
      _memoryCache.remove(_memoryCache.keys.first);
    }
  }

  List<_LoggedFood> _loggedFoods(List<MealLog> meals, List<ScanResult> scans, DateTime now) {
    final byName = <String, _LoggedFood>{};

    // 1. Build lookup maps for scan_history entries by ID and by clean product name
    final scanById = <String, ScanResult>{};
    final scanByName = <String, ScanResult>{};
    for (final scan in scans) {
      if (scan.scanId != null && scan.scanId!.isNotEmpty) {
        scanById[scan.scanId!] = scan;
      }
      if (scan.barcode != null && scan.barcode!.isNotEmpty) {
        scanById[scan.barcode!] = scan;
      }
      final nameKey = _foodKey(_cleanFoodName(scan.productName));
      if (nameKey.isNotEmpty && scan.effectiveFoodSwap?.alternatives.isNotEmpty == true) {
        scanByName[nameKey] = scan;
      }
    }

    // 2. Process meal logs — 1 meal log = 1 food dish candidate
    for (final meal in meals) {
      if (meal.consumptionConfirmed == false || meal.createdAt.isAfter(now) || meal.eventTime.isAfter(now)) {
        continue;
      }
      final itemNames = meal.items.map((item) => item.trim()).where((item) => item.isNotEmpty).toList();
      final mealName = itemNames.isNotEmpty ? itemNames.first : 'Meal';
      final key = _foodKey(mealName);
      if (!_isFoodName(key)) continue;

      final cleanKey = _foodKey(_cleanFoodName(mealName));
      final matchingScan = (meal.scanId != null ? scanById[meal.scanId] : null) ?? scanByName[cleanKey] ?? scanByName[key];
      final scanAlts = matchingScan?.effectiveFoodSwap?.alternatives ?? const <SwapAlternative>[];

      final photoUrl = meal.photoUrl?.trim().isNotEmpty == true ? meal.photoUrl!.trim() : (matchingScan?.userImageUrl ?? matchingScan?.imageUrl);

      final previous = byName[key];
      byName[key] = _LoggedFood(
        name: previous?.name ?? mealName,
        count: (previous?.count ?? 0) + 1,
        lastLoggedAt: previous == null || meal.eventTime.isAfter(previous.lastLoggedAt) ? meal.eventTime : previous.lastLoggedAt,
        imageUrl: photoUrl ?? previous?.imageUrl,
        isComponent: false,
        savedAlternatives: [...?previous?.savedAlternatives, ...scanAlts],
      );
    }

    // 3. Process scan_history entries directly
    for (final scan in scans) {
      if (scan.consumed != true || scan.createdAt.isAfter(now)) continue;
      final name = scan.productName.trim();
      final key = _foodKey(name);
      if (!_isFoodName(key)) continue;
      final previous = byName[key];
      byName[key] = _LoggedFood(
        name: previous?.name ?? name,
        count: (previous?.count ?? 0) + 1,
        lastLoggedAt: previous == null || scan.createdAt.isAfter(previous.lastLoggedAt) ? scan.createdAt : previous.lastLoggedAt,
        imageUrl: scan.userImageUrl?.trim().isNotEmpty == true ? scan.userImageUrl!.trim() : (scan.imageUrl?.trim().isNotEmpty == true ? scan.imageUrl!.trim() : previous?.imageUrl),
        savedAlternatives: [...?previous?.savedAlternatives, ...?scan.effectiveFoodSwap?.alternatives],
      );
    }
    final result = byName.values.toList()
      ..sort((a, b) {
        final byRecency = b.lastLoggedAt.compareTo(a.lastLoggedAt);
        return byRecency != 0 ? byRecency : b.count.compareTo(a.count);
      });
    return result;
  }

  String _cleanFoodName(String raw) {
    if (raw.trim().isEmpty) return 'Food';
    var name = raw.split(',').first.trim();
    final withIdx = name.toLowerCase().indexOf(' with ');
    if (withIdx > 0) {
      name = name.substring(0, withIdx).trim();
    }
    return name.isEmpty ? raw.trim() : name;
  }

  Map<String, dynamic> _normalizeAlternativePayload(Map<String, dynamic> item) {
    final whyBetter = item['whyBetterOption']?.toString().trim();
    if (whyBetter?.isNotEmpty == true) return item;

    final legacyWhyBetter = item['whyBetter']?.toString().trim();
    final reason = item['reason']?.toString().trim();
    final fallback = legacyWhyBetter?.isNotEmpty == true ? legacyWhyBetter : reason;
    if (fallback?.isNotEmpty != true) return item;

    return {...item, 'whyBetterOption': fallback};
  }

  List<SwapAlternative> _usableAlternatives(Iterable<SwapAlternative> candidates, String sourceName) {
    final sourceKey = _foodKey(sourceName);
    final cleanKey = _foodKey(_cleanFoodName(sourceName));
    final replacementTargets = _sourceFoodItems(sourceName).map(_foodKey).toSet()
      ..add(sourceKey)
      ..add(cleanKey);
    final seen = <String>{};
    final normalizedCandidates = candidates.map((alternative) => SwapAlternative.fromMap(alternative.toCardMap()));
    return normalizedCandidates
        .where((alternative) {
          final nameKey = _foodKey(alternative.name);
          final replacesKey = _foodKey(alternative.replaces ?? '');
          final matchesTarget = replacesKey.isEmpty || replacementTargets.contains(replacesKey) || replacesKey.contains(cleanKey) || cleanKey.contains(replacesKey);
          return nameKey.isNotEmpty &&
              nameKey != sourceKey &&
              seen.add(nameKey) &&
              alternative.reason?.trim().isNotEmpty == true &&
              matchesTarget &&
              alternative.imageKeyword?.trim().isNotEmpty == true;
        })
        .take(4)
        .toList();
  }

  bool _hasCompletePayload(Map<String, dynamic> item) {
    const requiredText = ['foodId', 'name', 'replaces', 'reason', 'category', 'tag', 'imageKeyword', 'impactLevel', 'whyBetterOption'];
    if (requiredText.any((key) => item[key]?.toString().trim().isNotEmpty != true)) {
      return false;
    }
    if (item['benefitTags'] is List && (item['benefitTags'] as List).isEmpty) {
      return false;
    }
    return true;
  }

  List<String> _sourceFoodItems(String sourceName) => sourceName.split(',').map((food) => food.trim()).where((food) => food.isNotEmpty).toList();

  String _foodKey(String value) => value.toLowerCase().replaceAll(RegExp('[^a-z0-9]+'), ' ').trim();

  bool _isFoodName(String key) => key.isNotEmpty && !const {'food', 'meal', 'dish', 'breakfast', 'lunch', 'dinner', 'snack', 'string', 'null', 'undefined'}.contains(key);
}

class _MemorySwapCacheEntry {
  const _MemorySwapCacheEntry({required this.alternatives, required this.expiresAt});

  final List<SwapAlternative> alternatives;
  final DateTime expiresAt;
}

class _LoggedFood {
  const _LoggedFood({
    required this.name,
    required this.count,
    required this.lastLoggedAt,
    this.imageUrl,
    this.isComponent = false,
    this.savedAlternatives = const [],
    this.negativeImpactContext = '',
    this.negativeImpactCount = 0,
  });

  final String name;
  final int count;
  final DateTime lastLoggedAt;
  final String? imageUrl;
  final bool isComponent;
  final List<SwapAlternative> savedAlternatives;
  final String negativeImpactContext;
  final int negativeImpactCount;

  _LoggedFood withNegativeSignal(NegativeFoodSignal signal) => _LoggedFood(
    name: name,
    count: count,
    lastLoggedAt: lastLoggedAt,
    imageUrl: imageUrl ?? signal.imageUrl,
    isComponent: isComponent,
    savedAlternatives: savedAlternatives,
    negativeImpactContext: signal.context,
    negativeImpactCount: signal.occurrenceCount,
  );
}
