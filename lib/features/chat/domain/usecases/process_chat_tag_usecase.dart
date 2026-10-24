import 'dart:convert';

import 'package:gutgood/core/ai/protocol/ai_constants.dart';
import 'package:gutgood/core/ai/validation/ai_response_validator.dart';
import 'package:gutgood/core/models/models.dart';
import 'package:gutgood/core/utils/ai_display_text.dart';
import 'package:gutgood/core/utils/logger_service.dart';
import 'package:gutgood/core/utils/model_utils.dart';

final _swapSourceFamilies = <String, RegExp>{
  'pizza': RegExp(r'\bpizzas?\b'),
  'bowl': RegExp(r'\b(bowls?|salads?)\b'),
  'burger': RegExp(r'\b(burgers?|sandwiches?|filled wraps?|bowls?)\b'),
  'taco': RegExp(r'\btacos?\b'),
  'noodles': RegExp(r'\b(noodles?|pasta)\b'),
  'mocktail': RegExp(r'\b(mocktails?|spritzers?)\b'),
  'pancake': RegExp(
    r'\b(pancakes?|hotcakes?|flapjacks?|waffles?|crepes?)\b',
  ),
};

String? _inferSwapSourceFromNarrative(String narrative) {
  final introduction = narrative
      .split(RegExp(r'\bRecommended Swaps\b', caseSensitive: false))
      .first
      .toLowerCase();
  final matches = <({int start, String food})>[];
  for (final matcher in _swapSourceFamilies.values) {
    final match = matcher.firstMatch(introduction);
    if (match != null) {
      matches.add((start: match.start, food: match.group(0)!));
    }
  }
  matches.sort((a, b) => a.start.compareTo(b.start));
  return matches.isEmpty ? null : matches.first.food;
}

ProductSwap? _swapFromExplicitRecommendation(
  String narrative, {
  required String sourceFoodName,
}) {
  final heading = RegExp(
    r'^\s*(?:#{1,6}\s*)?(?:\*\*|__)?\s*'
    r'(?:would i swap anything\??|recommended swaps?|suggested swaps?)'
    r'\s*(?:\*\*|__)?\s*:?\s*$',
    caseSensitive: false,
    multiLine: true,
  ).firstMatch(narrative);
  if (heading == null) return null;

  var section = narrative.substring(heading.end);
  final nextHeading = RegExp(
    r'^\s*(?:#{1,6}\s+|\*\*[^*\n]+\*\*\s*$)',
    multiLine: true,
  ).firstMatch(section);
  if (nextHeading != null) {
    section = section.substring(0, nextHeading.start);
  }

  final boldRecommendation = RegExp(
    r'\*\*([^*\n]{2,80})\*\*\s*(?::|[—–-])\s*(.+)',
  );
  final plainRecommendation = RegExp(
    r'^\s*(?:[-*•]\s*)?(.{2,80}?)\s*:\s*(.+)$',
  );
  for (final line in section.split('\n')) {
    final trimmed = line.trim();
    if (trimmed.isEmpty) continue;
    final match = boldRecommendation.firstMatch(trimmed) ??
        plainRecommendation.firstMatch(trimmed);
    if (match == null) continue;

    var title = match.group(1)!.trim().replaceAll(RegExp(r'[*_`]'), '');
    // Some responses place a food emoji before an unformatted title. Remove
    // only a leading emoji token; preserve non-English food names verbatim.
    final firstSpace = title.indexOf(' ');
    if (firstSpace > 0) {
      final firstToken = title.substring(0, firstSpace);
      final startsWithEmoji = firstToken.runes.any(
        (rune) =>
            rune >= 0x1f000 || (rune >= 0x2600 && rune <= 0x27bf),
      );
      if (startsWithEmoji) title = title.substring(firstSpace + 1).trimLeft();
    }
    final reason = match.group(2)!.trim();
    final normalizedTitle = title.toLowerCase();
    if (title.isEmpty ||
        reason.isEmpty ||
        normalizedTitle.contains('no swap') ||
        normalizedTitle.contains('keep the meal')) {
      continue;
    }

    // Preserve the model's explicit recommendation as a lightweight card.
    // Do not infer nutrition, brands, barcodes, or health benefits that were
    // not present in the response.
    return ProductSwap.fromMap({
      'foodId': title,
      'name': title,
      'title': title,
      'replaces': sourceFoodName,
      'reason': reason,
      'subtitle': reason,
      'imageKeyword': title,
      'tag': 'ALTERNATIVE',
      'whyBetterOption': reason,
    });
  }
  return null;
}

/// Maximum cards returned per generation; keep usable partial results.
const int kSwapCardCount = 4;

String _unescapeJsonQuotes(String source) {
  final slash = String.fromCharCode(92);
  return source.replaceAll('$slash$slash', slash).replaceAll('$slash"', '"');
}

/// Keep meaningful, distinct recommendations and hydrate matching catalog facts.
/// Catalog candidates are not recommendations until the response selects them.
List<ProductSwap> normalizeSwapCards(
  List<ProductSwap> swaps,
  List<ProductSwap> fallback, {
  String? sourceFoodName,
}) {
  final kept = <ProductSwap>[];
  final names = <String>{};
  final barcodes = <String>{};
  for (var swap in swaps) {
    final name = swap.title.trim().toLowerCase();
    if (name.isEmpty || name == 'string' || swap.subtitle.trim().isEmpty) {
      continue;
    }
    final replaces = swap.toAlternative().replaces?.trim().toLowerCase();
    if (name == replaces || replaces == 'none' || replaces == 'null') continue;
    final sourceName = sourceFoodName?.trim() ?? '';
    final source = (sourceName.isNotEmpty ? sourceName : replaces ?? '')
        .toLowerCase();
    // Keep suggestions in the source's recognizable dish family. Mixed
    // platters retain component swaps; breakfast griddle foods should not drift
    // into unrelated savory meals such as burgers.
    final isPlatter = RegExp(
      r'\b(platter|spread|assortment)\b',
    ).hasMatch(source);
    String? familyFor(String value) => _swapSourceFamilies.entries
        .where((entry) => entry.value.hasMatch(value))
        .firstOrNull
        ?.key;
    final sourceFamily = familyFor(source);
    final replacementFamily = familyFor(replaces ?? '');
    final mismatchedReplacement =
        sourceName.isNotEmpty &&
        sourceFamily != null &&
        replacementFamily != null &&
        sourceFamily != replacementFamily;
    if (!isPlatter) {
      final family = sourceFamily == null
          ? null
          : _swapSourceFamilies[sourceFamily];
      if (family != null && !family.hasMatch(name)) continue;
      if (source.contains('pizza') && name.endsWith('crust')) continue;
    }
    final matches = fallback.where(
      (candidate) =>
          (swap.barcode?.isNotEmpty == true &&
              candidate.barcode == swap.barcode) ||
          candidate.title.trim().toLowerCase() == name,
    );
    final product = matches.isEmpty ? null : matches.first;
    final details = swap.toAlternative();
    final generatedNutrition = details.nutrition;
    final hasCompleteTypicalEstimate =
        product == null &&
        generatedNutrition.calories != null &&
        [
          generatedNutrition.protein,
          generatedNutrition.totalFat,
          generatedNutrition.carbohydrates,
          generatedNutrition.fiber,
          generatedNutrition.sugars,
          generatedNutrition.saturatedFat,
          generatedNutrition.sodium,
          generatedNutrition.servingSize,
          generatedNutrition.basis,
        ].every((value) => value?.trim().isNotEmpty == true) &&
        RegExp(
          r'\b(?:estimated|estimate|typical)\b',
          caseSensitive: false,
        ).hasMatch(generatedNutrition.basis!);
    final unsupportedClaim = RegExp(
      r'\b(?:higher|lower|fewer|less|more|reduced?|increased?|decreased?|high|low)\s+'
      r'(?:(?:in|of|added|total|saturated|dietary)\s+)*'
      r'(?:calories?|kcal|protein|fib(?:er|re)|carbs?|carbohydrates?|fat|saturated fat|sugar|sodium|salt|glycemic index)\b'
      r'|\b(?:calories?|kcal|protein|fib(?:er|re)|carbs?|carbohydrates?|fat|saturated fat|sugar|sodium|salt|glycemic index)\s+'
      r'(?:(?:is|are)\s+)?(?:higher|lower|fewer|less|more|reduced?|increased?|decreased?|high|low)\b'
      r'|\b(?:omega[- ]?3|vitamins?|minerals?|antioxidants?|probiotics?|muscle recovery|heart health|sustained energy|easier (?:to digest|digestion)|reliev\w*|prevent\w*|treat\w*)\b',
      caseSensitive: false,
    );
    final hasUnsupportedComparison =
        product == null &&
        unsupportedClaim.hasMatch(
          '${swap.subtitle} ${details.whyBetterOption ?? ''}',
        );
    // Keep an otherwise suitable complete-dish swap when the model adds an
    // unverified nutrition/health comparison. Remove the claim instead of
    // discarding the whole card, so valid partial results still reach chat
    // and scan-result screens without presenting unsupported benefits.
    final reasonSource = sourceName.isNotEmpty
        ? sourceName
        : (details.replaces?.trim().isNotEmpty == true
              ? details.replaces!.trim()
              : 'the original meal');
    final safeReason = hasUnsupportedComparison || mismatchedReplacement
        ? 'A complete ${swap.title.trim()} alternative to $reasonSource.'
        : swap.subtitle;
    final supportedBenefits = details.benefits
        .where(
          (benefit) =>
              !hasUnsupportedComparison &&
              benefit.title.trim().isNotEmpty &&
              (product != null ||
                  !unsupportedClaim.hasMatch(
                    '${benefit.title} ${benefit.description}',
                  )),
        )
        .toList();
    final supportedTags = details.benefitTags
        .map((tag) => tag.trim())
        .where(
          (tag) =>
              !hasUnsupportedComparison &&
              tag.isNotEmpty &&
              (product != null || !unsupportedClaim.hasMatch(tag)),
        )
        .toList();
    final canonicalTags = supportedBenefits.isEmpty
        ? supportedTags
        : supportedBenefits.map((benefit) => benefit.title.trim()).toList();
    final tagsMatch =
        details.benefitTags.length == canonicalTags.length &&
        details.benefitTags.asMap().entries.every(
          (entry) => entry.value.trim() == canonicalTags[entry.key],
        );
    final needsSanitization =
        product != null ||
        hasUnsupportedComparison ||
        mismatchedReplacement ||
        (product == null && swap.toAlternative().impactLevel != 'unknown') ||
        details.nutrition.hasData ||
        swap.imageUrl != null ||
        swap.barcode != null ||
        swap.nutriscore != null ||
        supportedBenefits.length != details.benefits.length ||
        !tagsMatch ||
        unsupportedClaim.hasMatch(swap.tag);
    if (needsSanitization) {
      swap = ProductSwap.fromMap({
        ...details.toMap(),
        if (sourceName.isNotEmpty) 'replaces': sourceName,
        'foodId': product?.barcode ?? product?.title ?? swap.title,
        'name': product?.title ?? swap.title,
        'reason': safeReason,
        'subtitle': safeReason,
        'whyBetterOption': hasUnsupportedComparison || mismatchedReplacement
            ? safeReason
            : details.whyBetterOption,
        if (product == null && swap.toAlternative().impactLevel != 'unknown')
          'impactLevel': 'unknown',
        if (hasUnsupportedComparison) 'tag': 'ALTERNATIVE',
        'barcode': product?.barcode,
        'nutriscore': product?.nutriscore,
        'imageUrl': product?.imageUrl,
        'nutrition':
            (product?.toAlternative().nutrition ??
                    (hasCompleteTypicalEstimate
                        ? generatedNutrition
                        : const SwapNutrition()))
                .toMap(),
        'structuredBenefits': supportedBenefits
            .map((benefit) => benefit.toMap())
            .toList(),
        'benefitTags': canonicalTags,
        if (product == null && unsupportedClaim.hasMatch(swap.tag))
          'tag': 'ALTERNATIVE',
      });
    }
    final resolvedName = swap.title.trim().toLowerCase();
    final code = swap.barcode?.trim();
    if (names.contains(resolvedName) ||
        (code?.isNotEmpty == true && barcodes.contains(code))) {
      continue;
    }
    names.add(resolvedName);
    if (code?.isNotEmpty == true) barcodes.add(code!);
    kept.add(swap);
    if (kept.length == kSwapCardCount) break;
  }
  return kept;
}

class ProcessChatTagUseCase {
  ProcessChatTagUseCase();

  /// AI `0` has historically appeared as a schema/default placeholder. The
  /// existing food scoring rules do not yield zero from incomplete evidence,
  /// so only the deterministic scorer may establish a supported zero. Keep a
  /// model-authored zero unavailable until structured evidence can rescore it.
  static void _markUnsupportedModelZero(
    Map<String, dynamic> scanMap, {
    String? source,
  }) {
    final category = scanMap['category']?.toString().toLowerCase();
    final isBarcode =
        source?.toUpperCase().contains('BARCODE') == true ||
        scanMap['barcode']?.toString().trim().isNotEmpty == true;
    if (ModelUtils.tryParseScore(scanMap['score']) == 0 &&
        (category == 'food' ||
            category == 'meal' ||
            category == 'product' ||
            isBarcode)) {
      scanMap['scoreAvailable'] = false;
    }
  }

  static double? _validFieldConfidence(Object? raw) {
    final value = ModelUtils.parseNum(raw)?.toDouble();
    return value != null && value.isFinite && value >= 0 && value <= 1
        ? value
        : null;
  }

  static List<String> photoDetailIssues(AiAnalysisResult result) {
    if (result.verdict == Verdict.nonFood ||
        result.verdict == Verdict.uncertain) {
      return const [];
    }
    final scan = result.scan;
    if (scan == null) return const ['Missing scan object.'];
    return [
      if (scan.ingredients.isEmpty)
        'Missing visible food components in scan.ingredients.',
      if (scan.nutrients == null ||
          scan.nutrients!.toMap().values.every((value) => value == null))
        'Missing nutrition estimate: estimate the pictured portion when identifiable, or specify a typical-serving assumption.',
      if (!{
        'identification',
        'components',
        'portion',
        'nutrition',
      }.every(scan.confidenceByField.containsKey))
        'Missing field-level confidence for food identification, visible components, portion, and nutrition.',
      if (AiResponseValidator.hasNarrativeNutritionMismatch(scan, result.text))
        'A numeric nutrition claim in the narrative does not match the structured nutrient value; correct both to the same estimate and basis.',
      if (scan.rawData?['insight'] is! Map ||
          (scan.rawData!['insight'] as Map).isEmpty)
        'Missing insight object with specific positives, meaningful concerns, and nutrition observations.',
      if ((result.metadata['discardedSwapCount'] as num? ?? 0) > 0)
        'Some swaps were discarded: provide complete alternatives to the scanned dish, not additions or toppings, and omit unsupported nutrient comparisons.',
    ];
  }

  AiAnalysisResult call(
    String text, {
    String? userText,
    String? imageUrl,
    String? source,
    String? chatMessageId,
    bool isFinal = false,
    int? promptVersion,
    String? servedModel,
    List<ProductSwap> fallbackSwaps = const [],
    String? sourceFoodName,
  }) {
    var displayOutput = text;
    String? intent;
    String? imageMode;
    int? schemaVersion;
    String? verdict;
    ScanResult? scanData;
    MealLog? mealLog;
    final symptomLogs = <SymptomLog>[];
    var swapsList = <ProductSwap>[];
    Map<String, dynamic>? menuData;
    final metadata = <String, dynamic>{};

    // --- STEP 1: PARSING NEW UNIFIED DATA BLOCK ---
    final lowerText = text.toLowerCase();
    const unifiedTag = 'gutgood_data';
    const startTag = '[$unifiedTag]';
    const endTag = '[/$unifiedTag]';

    final tagIndex = lowerText.indexOf(startTag);
    Map<String, dynamic>? decoded;

    if (tagIndex != -1) {
      final endTagIndex = lowerText.indexOf(endTag, tagIndex + startTag.length);
      final isClosed = endTagIndex != -1;
      final content = isClosed
          ? text.substring(tagIndex + startTag.length, endTagIndex)
          : text.substring(tagIndex + startTag.length);

      try {
        final jsonStr = ModelUtils.extractJson(content);
        if (jsonStr != null) {
          decoded = jsonDecode(jsonStr) as Map<String, dynamic>;
        }
      } catch (e) {
        if (isFinal) {
          AppLogger.warning(
            'ProcessChatTagUseCase: Failed to parse unified data',
            error: e,
          );
        }
      }
    } else if (!RegExp(
      r'\[(INTENT|SYMPTOM|MEAL|SCAN|SWAPS|SCAN_CONTEXT|SWAPS_CONTEXT)\]',
      caseSensitive: false,
    ).hasMatch(text)) {
      // 🚀 ROBUST FALLBACK: If no tags are found, attempt to parse the entire text as JSON.
      // This handles cases where the AI is forced into JSON mode or ignores instructions.
      try {
        final jsonStr = ModelUtils.extractJson(text);
        if (jsonStr != null) {
          final rawDecoded = jsonDecode(jsonStr);
          if (rawDecoded is Map<String, dynamic>) {
            // Check if it's a flat scan object or a unified block
            if (rawDecoded.containsKey('scan') ||
                rawDecoded.containsKey('intent')) {
              decoded = rawDecoded;
            } else if (rawDecoded.containsKey('productName') ||
                rawDecoded.containsKey('score')) {
              // It's a flat scan object, wrap it for unified processing
              decoded = {'scan': rawDecoded};
            }
          }
        }
      } catch (_) {}
    }

    if (decoded != null) {
      intent = decoded['intent']?.toString();
      imageMode = decoded['image_mode']?.toString();
      schemaVersion = (decoded['v'] as num?)?.toInt();
      verdict = decoded['verdict']?.toString();

      if (decoded['scan'] != null && decoded['scan'] is Map<String, dynamic>) {
        final scanMap = Map<String, dynamic>.from(decoded['scan']);
        final trustedMode = source?.toUpperCase();
        // UNKNOWN is a fallback value, not a trustworthy UI mode. Gallery
        // uploads arrive through this path; keep the model's visually
        // detected label/menu mode instead of overwriting it with UNKNOWN.
        if (trustedMode != ImageMode.unknown &&
            ImageMode.all.contains(trustedMode)) {
          imageMode = trustedMode;
          decoded['image_mode'] = trustedMode;
        }
        final isFoodPhoto = imageMode?.toUpperCase() == ImageMode.food;
        if (isFoodPhoto) {
          // A plated-food photo cannot establish label-only facts or package data.
          scanMap['category'] = 'meal';
          // Consumption must come from the user's confirmation control, never
          // from the model's guess based on an uploaded food image.
          scanMap['consumed'] = null;
          for (final key in [
            'allergens',
            'additives',
            'servingsPerPack',
            'portionEaten',
            'nutriscore',
            'novaGroup',
            'barcode',
          ]) {
            scanMap[key] = null;
          }
          scanMap['additiveItems'] = <String>[];
          scanMap['brand'] = '';
          if (!(userText?.toLowerCase().contains('organic') ?? false)) {
            scanMap['isOrganic'] = null;
          }
          final mealItems = decoded['meal'] is Map
              ? (decoded['meal'] as Map)['items']
              : null;
          if ((scanMap['ingredients'] is! List ||
                  (scanMap['ingredients'] as List).isEmpty) &&
              mealItems is List) {
            scanMap['ingredients'] = mealItems
                .whereType<Map>()
                .where(
                  (item) =>
                      item['name']?.toString().trim().isNotEmpty == true &&
                      item['name']?.toString().toLowerCase() !=
                          scanMap['productName']?.toString().toLowerCase(),
                )
                .map(
                  (item) => {
                    'name': item['name'],
                    'impact': 'Identified in photo; recipe not verified.',
                    'colorName': 'gray',
                    'confidence': item['confidence'],
                  },
                )
                .toList();
          }
          final photoIngredients = scanMap['ingredients'];
          if (photoIngredients is List) {
            scanMap['ingredients'] = photoIngredients
                .whereType<Map>()
                .where((ingredient) {
                  final name =
                      ingredient['name']?.toString().toLowerCase() ?? '';
                  final hiddenClaim = RegExp(
                    'whole wheat|whole grain|organic|gluten.free',
                  ).hasMatch(name);
                  return !hiddenClaim ||
                      (userText?.toLowerCase().contains(name) ?? false);
                })
                .map((ingredient) {
                  final item = Map<String, dynamic>.from(ingredient);
                  if (item['confidence'] == 1) item['confidence'] = null;
                  item['quantity'] = null;
                  return item;
                })
                .toList();
          }
          if (decoded['meal'] is Map) {
            final meal = Map<String, dynamic>.from(decoded['meal']);
            final type = meal['mealType']?.toString().toLowerCase();
            if (type != null &&
                !(userText?.toLowerCase().contains(type) ?? false)) {
              meal['mealType'] = null;
            }
            meal['foodTags'] = <String>[];
            decoded['meal'] = meal;
            // ScanResult reads the meal block while resolving a fallback dish
            // name; the unified payload otherwise keeps it as a sibling of scan.
            scanMap['meal'] = meal;
          }
          // Validate nutrition before persistence. Preserve only finite,
          // nonnegative values with an explicit pictured-portion or typical-
          // serving basis; never silently relabel values to fit the UI.
          final nutrients = ModelUtils.parseMap(scanMap['nutrients']);
          const nutrientFields = {
            'calories',
            'fat',
            'saturatedFat',
            'carbs',
            'sugars',
            'fiber',
            'proteins',
            'salt',
          };
          final cleanNutrients = <String, dynamic>{};
          for (final field in nutrientFields) {
            final value = ModelUtils.parseNum(nutrients[field]);
            if (value != null && value.isFinite && value >= 0) {
              cleanNutrients[field] = value;
            }
          }
          final fieldConfidence = ModelUtils.parseMap(
            scanMap['confidenceByField'],
          );
          final basis = scanMap['nutritionBasis']?.toString();
          final serving = scanMap['servingSize']?.toString().trim();
          // The restored legacy prompt schema predates nutritionBasis. Its
          // type rules define scan.nutrients per serving, so preserve those
          // estimates instead of dropping them when the basis key is absent.
          final resolvedBasis =
              basis ??
              (!scanMap.containsKey('nutritionBasis') &&
                      cleanNutrients.isNotEmpty
                  ? (serving?.isNotEmpty == true
                        ? 'per_serving'
                        : 'pictured_portion')
                  : null);
          // Confidence describes uncertainty; it must not erase valid model
          // estimates from the user's scan result. Keep estimates when their
          // values and serving basis are valid, and preserve confidence below.
          if (resolvedBasis == 'pictured_portion' &&
              cleanNutrients.isNotEmpty) {
            scanMap['nutritionBasis'] = resolvedBasis;
            scanMap['servingSize'] = null;
            scanMap['nutrients'] = cleanNutrients;
          } else if (resolvedBasis == 'per_serving' &&
              serving?.isNotEmpty == true &&
              cleanNutrients.isNotEmpty) {
            scanMap['nutritionBasis'] = resolvedBasis;
            scanMap['servingSize'] =
                serving!.startsWith('Estimated typical serving:')
                ? serving
                : 'Estimated typical serving: $serving';
            scanMap['nutrients'] = cleanNutrients;
          } else {
            scanMap['nutrients'] = null;
            scanMap['servingSize'] = null;
            scanMap['nutritionBasis'] = null;
          }
          scanMap['nutritionEstimated'] = true;
          const supportedLevels = {'low', 'moderate', 'high', 'unknown'};
          final rawLevels = ModelUtils.parseMap(scanMap['nutrientLevels']);
          final cleanLevels = <String, String>{};
          for (final key in ['sugars', 'salt', 'fat', 'saturated-fat']) {
            final level = rawLevels[key]?.toString().toLowerCase();
            if (level != null && supportedLevels.contains(level)) {
              cleanLevels[key] = level;
            }
          }
          scanMap['nutrientLevels'] = cleanLevels.isEmpty ? null : cleanLevels;
          const confidenceFields = {
            'identification',
            'components',
            'portion',
            'nutrition',
          };
          scanMap['confidenceByField'] = {
            for (final field in confidenceFields)
              if (fieldConfidence.containsKey(field))
                field: _validFieldConfidence(fieldConfidence[field]),
          };
          final cycle = scanMap['cycleInsight'];
          if (cycle is Map) {
            final cycleMap = Map<String, dynamic>.from(cycle);
            for (final key in ['phase', 'description']) {
              final value = cycleMap[key]?.toString().trim().toLowerCase();
              if (value == 'string' ||
                  value == 'null' ||
                  value == 'unknown' ||
                  value == '') {
                cycleMap[key] = null;
              }
            }
            final tags = cycleMap['tags'];
            if (tags is List) {
              cycleMap['tags'] = tags
                  .where(
                    (tag) =>
                        tag is Map &&
                        tag.values.every(
                          (value) =>
                              value?.toString().toLowerCase() != 'string',
                        ),
                  )
                  .toList();
            }
            if (cycleMap['phase'] == null &&
                cycleMap['description'] == null &&
                (cycleMap['tags'] as List?)?.isEmpty != false) {
              scanMap['cycleInsight'] = null;
            } else {
              scanMap['cycleInsight'] = cycleMap;
            }
          }
        }
        if (decoded['menu'] != null) {
          scanMap['menu'] = decoded['menu'];
        }
        // The layered insight (positives / ranked concerns / nutrition /
        // personalised / warnings) lives as a sibling of "scan" in the unified
        // block, so fold it in here — the scan model can't see it otherwise.
        if (decoded['insight'] != null) {
          scanMap['insight'] = decoded['insight'];
        }
        _markUnsupportedModelZero(scanMap, source: source);
        // 🚀 Professional ID Mapping: Ensure the scanId used in Firestore (convention: msgId_scan)
        // is attached to the model so hydration works correctly when viewing full reports.
        // We also pass 'decoded' as rawData so all context (meal strategy, etc.) is preserved.
        final rawData = Map<String, dynamic>.from(decoded)..['scan'] = scanMap;
        scanData = ScanResult.fromMap(scanMap).copyWith(
          source: imageMode ?? source,
          userImageUrl: imageUrl,
          chatMessageId: chatMessageId,
          scanId: chatMessageId != null ? '${chatMessageId}_scan' : null,
          rawData: rawData,
        );
      }

      if (decoded['menu'] != null && decoded['menu'] is Map<String, dynamic>) {
        menuData = decoded['menu'];
      } else if (intent == 'menu_analysis' || source == 'menu') {
        // Support unified format where menu items are in 'scan' and strategy is in 'meal'
        menuData = decoded;
      }

      final resolvedMode = (imageMode ?? source ?? '').toUpperCase();
      final resolvedIntent = (intent ?? '').toUpperCase();
      final isLabelOrMenuScan =
          resolvedMode.contains('LABEL') ||
          resolvedMode.contains('MENU') ||
          resolvedMode.contains('PACKAGED_PRODUCT') ||
          resolvedIntent.contains('LABEL') ||
          resolvedIntent.contains('MENU') ||
          resolvedIntent.contains('INGREDIENT');

      if (decoded['meal'] != null &&
          decoded['meal'] is Map<String, dynamic> &&
          !isLabelOrMenuScan) {
        if (scanData == null) {
          mealLog = MealLog.fromMap({
            ...decoded['meal'],
            'photoUrl': imageUrl,
            'chatMessageId': chatMessageId,
          }).copyWith(source: source ?? 'chat');
        }
      }

      if (decoded['symptoms'] != null) {
        final rawSymptoms = decoded['symptoms'];
        if (rawSymptoms is List) {
          for (final s in rawSymptoms) {
            if (s is Map) {
              final map = Map<String, dynamic>.from(s);
              symptomLogs.add(
                SymptomLog.fromMap({
                  ...map,
                  'chatMessageId': chatMessageId,
                }).copyWith(
                  source: source ?? 'chat',
                  provenance: RecordProvenance.aiExtracted,
                ),
              );
            } else if (s != null && s.toString().trim().isNotEmpty) {
              symptomLogs.add(
                SymptomLog(
                  symptom: s.toString().trim(),
                  chatMessageId: chatMessageId,
                  createdAt: DateTime.now(),
                  source: source ?? 'chat',
                  provenance: RecordProvenance.aiExtracted,
                ),
              );
            }
          }
        } else if (rawSymptoms is Map) {
          final map = Map<String, dynamic>.from(rawSymptoms);
          symptomLogs.add(
            SymptomLog.fromMap({
              ...map,
              'chatMessageId': chatMessageId,
            }).copyWith(
              source: source ?? 'chat',
              provenance: RecordProvenance.aiExtracted,
            ),
          );
        } else if (rawSymptoms is String && rawSymptoms.trim().isNotEmpty) {
          symptomLogs.add(
            SymptomLog(
              symptom: rawSymptoms.trim(),
              chatMessageId: chatMessageId,
              createdAt: DateTime.now(),
              source: source ?? 'chat',
              provenance: RecordProvenance.aiExtracted,
            ),
          );
        }
      }

      if (decoded['swaps'] != null && decoded['swaps'] is List) {
        swapsList = ModelUtils.parseModelList<ProductSwap>(
          decoded['swaps'],
          ProductSwap.fromMap,
        );
      }

      if (decoded['metadata'] != null &&
          decoded['metadata'] is Map<String, dynamic>) {
        metadata.addAll(decoded['metadata']);
      }
    }

    // --- STEP 2: LEGACY FALLBACK FOR HISTORICAL MESSAGES ---
    if (intent == null &&
        scanData == null &&
        mealLog == null &&
        symptomLogs.isEmpty &&
        swapsList.isEmpty) {
      final legacyTags = [
        'INTENT',
        'SYMPTOM',
        'MEAL',
        'SCAN',
        'SWAPS',
        'SCAN_CONTEXT',
        'SWAPS_CONTEXT',
      ];
      final isExplicitSwapRequest = RegExp(
        r'\b(swap|swaps|alternative|alternatives)\b',
        caseSensitive: false,
      ).hasMatch(userText ?? '');
      for (final tag in legacyTags) {
        if (tag == 'SWAPS_CONTEXT' && !isExplicitSwapRequest) continue;
        final lStart = '[${tag.toLowerCase()}]';
        final lEnd = '[/${tag.toLowerCase()}]';
        final lIndex = lowerText.indexOf(lStart);
        if (lIndex != -1) {
          final lEndIndex = lowerText.indexOf(lEnd, lIndex + lStart.length);
          final lContent = lEndIndex != -1
              ? text.substring(lIndex + lStart.length, lEndIndex)
              : text.substring(lIndex + lStart.length);
          try {
            var jsonStr = ModelUtils.extractJson(
              lContent,
              isArray: tag == 'SWAPS',
            );
            if (jsonStr == null && tag == 'SWAPS_CONTEXT') {
              jsonStr = ModelUtils.extractJson(_unescapeJsonQuotes(lContent));
            }
            if (jsonStr != null) {
              final decoded = jsonDecode(jsonStr);
              if (tag == 'INTENT' && decoded is Map) {
                intent = decoded['category']?.toString();
                if (decoded['confidence'] != null) {
                  metadata['intentConfidence'] = (decoded['confidence'] as num)
                      .toDouble();
                }
              } else if ((tag == 'SCAN' || tag == 'SCAN_CONTEXT') &&
                  decoded is Map) {
                final scanMap = Map<String, dynamic>.from(decoded);
                _markUnsupportedModelZero(scanMap, source: source);
                scanData = ScanResult.fromMap(scanMap).copyWith(
                  source: source,
                  userImageUrl: imageUrl,
                  chatMessageId: chatMessageId,
                  scanId: chatMessageId != null
                      ? '${chatMessageId}_scan'
                      : null,
                  rawData: scanMap,
                );
              } else if (tag == 'MEAL' && decoded is Map) {
                mealLog = MealLog.fromMap(
                  Map<String, dynamic>.from(decoded),
                ).copyWith(source: source ?? 'chat');
              } else if (tag == 'SYMPTOM' && decoded is Map) {
                symptomLogs.add(
                  SymptomLog.fromMap(
                    Map<String, dynamic>.from(decoded),
                  ).copyWith(
                    source: source ?? 'chat',
                    provenance: RecordProvenance.aiExtracted,
                  ),
                );
              } else if (tag == 'SWAPS') {
                swapsList = ModelUtils.parseModelList<ProductSwap>(
                  decoded,
                  ProductSwap.fromMap,
                );
              } else if (tag == 'SWAPS_CONTEXT' &&
                  decoded is Map &&
                  decoded['items'] is List) {
                swapsList = ModelUtils.parseModelList<ProductSwap>(
                  decoded['items'],
                  ProductSwap.fromMap,
                );
              }
            }
          } catch (_) {}
        }
      }
    }

    // The AI's structured extraction is the sole Chat source for symptom
    // records. Keep the exact user message with each extracted record, and
    // collapse duplicate names within one response before deterministic
    // message/index document IDs are assigned by the persister.
    final originalMessage = userText;
    final seenSymptoms = <String>{};
    final uniqueSymptoms = <SymptomLog>[];
    for (final symptom in symptomLogs) {
      final normalizedName = symptom.symptom
          .toLowerCase()
          .replaceAll(RegExp('[^a-z0-9]+'), ' ')
          .trim();
      if (normalizedName.isEmpty ||
          normalizedName == 'unknown' ||
          normalizedName == 'string' ||
          !seenSymptoms.add(normalizedName)) {
        continue;
      }
      uniqueSymptoms.add(
        symptom.copyWith(
          originalMessage: originalMessage?.trim().isNotEmpty == true
              ? originalMessage
              : symptom.originalMessage,
        ),
      );
    }
    symptomLogs
      ..clear()
      ..addAll(uniqueSymptoms);

    // --- STEP 2.6: ENRICH SYMPTOMS WITH FOOD NAME AND IMAGE URL ---
    final resolvedFoodName =
        scanData?.productName ??
        (mealLog != null && mealLog.items.isNotEmpty
            ? mealLog.items.join(', ')
            : null);
    final resolvedImageUrl =
        imageUrl ?? scanData?.userImageUrl ?? scanData?.imageUrl;

    if (symptomLogs.isNotEmpty &&
        (resolvedFoodName != null || resolvedImageUrl != null)) {
      final enrichedSymptoms = symptomLogs
          .map(
            (s) => s.copyWith(
              foodName: s.foodName ?? resolvedFoodName,
              imageUrl: s.imageUrl ?? resolvedImageUrl,
            ),
          )
          .toList();
      symptomLogs
        ..clear()
        ..addAll(enrichedSymptoms);
    }

    // --- STEP 3: UI STRIPPING ---
    displayOutput = stripAiStructuredDataForDisplay(text);

    final normalizedSwapSourceFoodName =
        sourceFoodName?.trim().isNotEmpty == true
        ? sourceFoodName!.trim()
        : (scanData?.productName.trim().isNotEmpty == true
              ? scanData!.productName.trim()
              : (mealLog?.items.isNotEmpty == true
                    ? mealLog!.items.join(', ')
                    : _inferSwapSourceFromNarrative(displayOutput)));
    if (swapsList.isEmpty &&
        imageMode?.toUpperCase() == ImageMode.food &&
        normalizedSwapSourceFoodName?.isNotEmpty == true) {
      final proseSwap = _swapFromExplicitRecommendation(
        displayOutput,
        sourceFoodName: normalizedSwapSourceFoodName!,
      );
      if (proseSwap != null) swapsList = [proseSwap];
    }
    if (normalizedSwapSourceFoodName?.isNotEmpty == true &&
        (intent?.toUpperCase().contains('SWAP') == true ||
            swapsList.isNotEmpty)) {
      metadata['swapSourceFoodName'] = normalizedSwapSourceFoodName;
    }
    final returnedSwapCount = swapsList.length;
    final returnedSwapNames = swapsList
        .map((swap) => swap.title.trim())
        .where((name) => name.isNotEmpty)
        .toList();
    swapsList = normalizeSwapCards(
      swapsList,
      fallbackSwaps,
      sourceFoodName: normalizedSwapSourceFoodName,
    );
    if (returnedSwapCount > swapsList.length) {
      metadata['discardedSwapCount'] = returnedSwapCount - swapsList.length;
      final acceptedNames = swapsList
          .map((swap) => swap.title.trim().toLowerCase())
          .toSet();
      final discardedNames = returnedSwapNames
          .where((name) => !acceptedNames.contains(name.toLowerCase()))
          .toSet()
          .toList();
      if (discardedNames.isNotEmpty) {
        metadata['discardedSwapNames'] = discardedNames;
      }
    }

    if (scanData?.rawData != null) {
      final raw = Map<String, dynamic>.from(scanData!.rawData!);
      raw['swaps'] = swapsList.map((swap) => swap.toMap()).toList();
      final rawScan = ModelUtils.parseMap(raw['scan']);
      rawScan['swaps'] = raw['swaps'];
      raw['scan'] = rawScan;
      scanData = scanData.copyWith(rawData: raw);
    }

    // 🚀 Professional Sync: Ensure swaps are attached to scanData for consistent UI & persistence.
    if (scanData != null) {
      scanData = scanData.copyWith(swaps: swapsList);
    }

    final confidence = (metadata['confidence'] as num?)?.toDouble();

    // J-4 §17: stamp every extracted record with the serving prompt/model.
    // Versions ride the sub-objects (the persisted artifacts); the carrier
    // result stays lean.
    if (promptVersion != null || servedModel != null) {
      scanData = scanData?.copyWith(
        promptVersion: promptVersion,
        model: servedModel,
      );
      mealLog = mealLog?.copyWith(
        promptVersion: promptVersion,
        model: servedModel,
      );
      for (var i = 0; i < symptomLogs.length; i++) {
        // Keyword fallbacks are regex-detected from the user's own text, not
        // extracted by the prompt — stamping them would misattribute provenance.
        if (symptomLogs[i].provenance == RecordProvenance.keywordFallback) {
          continue;
        }
        symptomLogs[i] = symptomLogs[i].copyWith(
          promptVersion: promptVersion,
          model: servedModel,
        );
      }
    }

    return AiAnalysisResult(
      text: displayOutput,
      intent: intent,
      imageMode: imageMode,
      scan: scanData,
      meal: mealLog,
      symptoms: symptomLogs,
      swaps: swapsList,
      menu: menuData,
      metadata: metadata,
      confidence: confidence,
      schemaVersion: schemaVersion,
      verdict: verdict,
    );
  }
}
