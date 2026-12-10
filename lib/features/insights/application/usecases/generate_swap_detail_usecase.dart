import 'dart:convert';

import 'package:gutgood/core/ai/prompts/ai_personalization_context.dart';
import 'package:gutgood/core/ai/prompts/prompt_catalog.dart';
import 'package:gutgood/core/ai/protocol/ai_constants.dart';
import 'package:gutgood/core/models/insights/food_swap.dart';
import 'package:gutgood/core/models/insights/swap_request_context.dart';
import 'package:gutgood/core/models/user/user_profile.dart';
import 'package:gutgood/core/utils/model_utils.dart';
import 'package:gutgood/features/chat/domain/repositories/chat_repository.dart';
import 'package:gutgood/infrastructure/firebase/firestore/swap_recommendation_firestore_service.dart';

/// Generates and caches detail-only benefits, ingredients, nutrition, and a
/// contextual GutGood tip the first time a swap detail screen is opened.
class GenerateSwapDetailUseCase {
  GenerateSwapDetailUseCase({required ChatRepository chatRepository, required SwapRecommendationFirestoreService swapCache}) : _chatRepository = chatRepository, _swapCache = swapCache;

  final ChatRepository _chatRepository;
  final SwapRecommendationFirestoreService _swapCache;

  static final Map<String, Future<SwapDetailEnrichment?>> _inFlight = {};
  static final Map<String, SwapDetailEnrichment> _memoryCache = {};

  Future<SwapDetailEnrichment?> execute({required SwapAlternative alternative, required String sourceFoodName, UserProfile? profile}) {
    final requestContext = _buildRequestContext(alternative: alternative, sourceFoodName: sourceFoodName, profile: profile);
    final key = <Object?>[AiVersions.swapDetailPromptVersion, profile?.uid ?? '', jsonEncode(requestContext.toMap())].join('|');
    final memoryCached = _memoryCache[key];
    if (memoryCached != null) return Future.value(memoryCached);
    final activeRequest = _inFlight[key];
    if (activeRequest != null) return activeRequest;

    final request = _loadOrGenerate(alternative: alternative, sourceFoodName: sourceFoodName, requestContext: requestContext, profile: profile);
    _inFlight[key] = request;
    return request
        .then((details) {
          if (details != null) {
            _memoryCache[key] = details;
            while (_memoryCache.length > 32) {
              _memoryCache.remove(_memoryCache.keys.first);
            }
          }
          return details;
        })
        .whenComplete(() {
          if (identical(_inFlight[key], request)) _inFlight.remove(key);
        });
  }

  Future<SwapDetailEnrichment?> _loadOrGenerate({required SwapAlternative alternative, required String sourceFoodName, required SwapRequestContext requestContext, UserProfile? profile}) async {
    final cached = await _swapCache.getCachedSwapDetails(
      sourceFoodName: sourceFoodName,
      alternativeName: alternative.name,
      requestContext: requestContext,
      promptVersion: AiVersions.swapDetailPromptVersion,
    );
    if (cached != null && _isComplete(cached)) return cached;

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
    final systemInstruction = clientProfileBlock.isNotEmpty ? '$_instruction\n\n=================== ACTIVE USER & TURN CONTEXT ===================\n\n$clientProfileBlock' : _instruction;

    final promptContext = requestContext.toPromptMap();
    final response = StringBuffer();
    await for (final chunk in _chatRepository.sendMessageStream(
      systemInstruction: systemInstruction,
      history: const [],
      userText: ModelUtils.safeJsonEncode(promptContext),
      intent: 'meal_swaps',
      usageType: 'system',
      promptVersion: AiVersions.swapDetailPromptVersion,
    )) {
      response.write(chunk);
    }
    if (_chatRepository.lastResponseTruncated) {
      throw const FormatException('The swap detail response was incomplete.');
    }

    var candidate = response.toString().trim();
    Object? decoded;
    for (var attempt = 0; attempt < 3; attempt++) {
      try {
        decoded = jsonDecode(candidate);
      } on FormatException {
        final extracted = ModelUtils.extractJson(candidate);
        if (extracted == null) {
          throw const FormatException('The swap detail response was not valid JSON.');
        }
        candidate = extracted;
        decoded = jsonDecode(candidate);
      }

      // Some proxy responses serialize the model's JSON as a JSON string, or
      // wrap it in a `text` field. Unwrap either form before validating fields.
      if (decoded is String) {
        candidate = decoded.trim();
        continue;
      }
      if (decoded is Map && decoded['text'] is String) {
        candidate = (decoded['text'] as String).trim();
        continue;
      }
      break;
    }
    if (decoded is! Map) {
      throw const FormatException('The swap detail response was not an object.');
    }
    final details = SwapDetailEnrichment.fromMap(Map<String, dynamic>.from(decoded));
    if (!_isComplete(details)) {
      throw const FormatException('The swap detail response was missing required details.');
    }

    // Wait for persistence before completing the load so navigating away or
    // closing the app immediately does not race the cache write. A failed
    // write must not hide valid details from this screen, so retry once and
    // then return the generated result either way.
    var cachedSuccessfully = false;
    for (var attempt = 0; attempt < 2 && !cachedSuccessfully; attempt++) {
      try {
        cachedSuccessfully = await _swapCache.saveSwapDetails(
          sourceFoodName: sourceFoodName,
          alternativeName: alternative.name,
          requestContext: requestContext,
          promptVersion: AiVersions.swapDetailPromptVersion,
          details: details,
        );
      } catch (_) {
        // Cache failures should not discard a valid generated response.
      }
      if (!cachedSuccessfully && attempt == 0) {
        await Future<void>.delayed(const Duration(milliseconds: 250));
      }
    }
    return details;
  }

  bool _isComplete(SwapDetailEnrichment details) {
    final nutrition = details.nutrition;
    return details.benefits.length == 3 &&
        details.benefits.every((benefit) => benefit.title.trim().isNotEmpty && benefit.description.trim().isNotEmpty) &&
        details.ingredients.length >= 4 &&
        details.ingredients.length <= 6 &&
        details.ingredients.every((item) => item.name.trim().isNotEmpty && item.description.trim().isNotEmpty) &&
        nutrition.calories != null &&
        _hasValue(nutrition.protein) &&
        _hasValue(nutrition.totalFat) &&
        _hasValue(nutrition.carbohydrates) &&
        _hasValue(nutrition.servingSize) &&
        _hasValue(nutrition.basis) &&
        details.hasGutGoodTip;
  }

  bool _hasValue(String? value) => value?.trim().isNotEmpty == true;

  SwapRequestContext _buildRequestContext({required SwapAlternative alternative, required String sourceFoodName, required UserProfile? profile}) => SwapRequestContext(
    sourceFood: sourceFoodName.trim(),
    alternativeFood: alternative.name.trim(),
    category: alternative.category.trim(),
    swapReason: alternative.reason?.trim() ?? '',
    whyBetterOption: alternative.whyBetterOption?.trim() ?? '',
    benefitTags: alternative.benefitTags,
    nutritionBasis: 'one typical serving',
    personalization: AiPersonalizationContext(
      goals: profile?.goals ?? const [],
      sensitivities: profile?.sensitivities ?? const [],
      lifestyle: profile?.lifestyle ?? const [],
      cyclePhase: profile?.cyclePhase,
      cycleSyncEnabled: profile?.cycleSyncEnabled ?? false,
      aiPreferences: profile?.aiPrefs,
    ).toCacheMap(use: AiPersonalizationUse.recommendation),
  );

  static const String _instruction = '''
Create the detail content for the swap alternative using the source food, alternative name, category, and card explanation in the request. This request runs only when the user opens the detail screen; return the full detail data needed by that screen.
Return only a JSON object in this exact shape:
{
  "benefits": [
    {"title":"Whole-grain base","description":"Uses a whole-grain crust for a hearty texture.","icon":"leaf"},
    {"title":"Vegetable toppings","description":"Includes vegetables as part of the pizza.","icon":"sprout"},
    {"title":"Familiar format","description":"Keeps the familiar pizza style for an easy swap.","icon":"heart"}
  ],
  "ingredients": [
    {"name":"Whole-wheat crust","description":"Whole grains","imageKeyword":"whole wheat crust"},
    {"name":"Tomato sauce","description":"Savory tomato base","imageKeyword":"tomato sauce"},
    {"name":"Mozzarella","description":"Creamy cheese","imageKeyword":"mozzarella cheese"},
    {"name":"Bell peppers","description":"Sweet vegetables","imageKeyword":"bell peppers"}
  ],
  "nutrition": {
    "calories": 420,
    "protein": "18 g",
    "totalFat": "12 g",
    "carbohydrates": "58 g",
    "servingSize": "1 serving (350 g)",
    "basis": "Estimated typical serving"
  },
  "gutGoodTip": "Add a side of roasted vegetables to bring more variety to this meal."
}

Requirements:
- Return exactly 3 distinct, swap-specific benefit objects with concise titles, one short explanation, and an icon from: heart, dumbbell, arrow_down, fiber, sprout, leaf, flame.
- Make each benefit explain a concrete feature of this alternative that is relevant to choosing it instead of the named source food. Avoid generic filler and repeated wording.
- Only make nutrient or health-related claims supported by the returned typical nutrition and named ingredients. Never claim the alternative has less sugar, fat, or another nutrient than the source unless comparable source-food values are supplied; sugar is not part of this response's nutrition fields.
- Ground benefits in the named dish, its common ingredients, and the nutrition values returned here. Treat ingredients as typical components, not a confirmed recipe. Do not invent exact ingredient quantities, nutrient comparisons with the source, medical effects, symptom relief, or health outcomes.
- Return 4 to 6 common, typical ingredients for the named alternative. Do not claim these are the exact restaurant recipe; list plausible typical ingredients only.
- Each ingredient description is a short culinary or nutrition label, at most 4 words. imageKeyword should be a simple food name suitable for a thumbnail.
- Estimate calories, protein, total fat, and carbohydrates for one clearly described typical serving. Return every nutrition field shown, with realistic rounded values, units, servingSize, and an explicit typical-serving basis.
- Return `gutGoodTip` as one short, practical sentence (about 8–18 words) that helps the user enjoy or round out this specific alternative. Base it on the named alternative, its typical ingredients, nutrition, and the source-food comparison supplied in the request. Avoid generic filler, unsupported medical or symptom claims, guarantees, and claims that are not supported by the response data. If there is no meaningful nutrition-specific tip, give a useful serving or pairing suggestion grounded in the dish.
- Personalization may affect the selection and wording of `benefits` and `gutGoodTip` only. Do not use profile data to alter the ingredient list or nutrition estimate.
- The server appends the caller's authoritative profile context to the system instruction. Use it as the only source for profile preferences, applying only relevant guidance without repeating profile labels mechanically.
- When a supplied goal or lifestyle is meaningfully relevant to the alternative, make at least one of the three benefits explain that specific fit using a listed ingredient or returned nutrition value. Keep the other benefits distinct and food-specific; do not force personalization when there is no real connection.
- Treat listed sensitivities as constraints for both benefits and the tip. Never claim the alternative is safe, free of an allergen, or suitable for a sensitivity based on a typical ingredient list. If a typical ingredient may conflict, avoid presenting it as a benefit and clearly advise checking the actual recipe or preparation.
- Mention cycle phase in a benefit or tip only when Cycle Sync is enabled and the server profile supplies an active phase, and the food has a reasonable, specific connection to that phase. Do not infer hormonal effects, symptoms, or medical benefits.
- Before writing `gutGoodTip`, inspect the profile context appended by the server. When a supplied goal, sensitivity, or lifestyle factor is relevant to the dish, the tip must give a concrete action that clearly addresses it; a generic pairing suggestion is not acceptable in that case. Name the goal or lifestyle naturally when that makes the relevance clear.
- Ground the personalized tip in the alternative's listed typical ingredients and returned nutrition; use only those listed ingredients and nutrients, and do not repeat profile values without useful advice.
- If the server profile context is empty or unrelated, still return a practical tip specific to the alternative and its food composition; never invent a goal, sensitivity, lifestyle factor, or cycle phase.
- Do not include fiber, sugars, saturatedFat, sodium, or any fields outside this exact response shape. Do not include prose, Markdown, or null values.
''';
}
