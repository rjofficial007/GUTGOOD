import 'dart:convert';

import 'package:gutgood/core/ai/classification/explicit_symptom_report_detector.dart';
import 'package:gutgood/core/ai/protocol/ai_constants.dart';
import 'package:gutgood/core/ai/validation/ai_response_validator.dart';
import 'package:gutgood/core/models/models.dart';
import 'package:gutgood/core/scoring/scoring.dart';
import 'package:gutgood/core/utils/ai_display_text.dart';
import 'package:gutgood/core/utils/logger_service.dart';
import 'package:gutgood/core/utils/model_utils.dart';
import 'package:gutgood/core/utils/nutrient_inference_utils.dart';
import 'package:gutgood/features/insights/domain/utils/negative_food_evidence.dart';

final _swapSourceFamilies = <String, RegExp>{
  'pizza': RegExp(r'\b(pizzas?|flatbreads?|crusts?|pies?|margheritas?)\b', caseSensitive: false),
  'bowl': RegExp(r'\b(bowls?|salads?|plates?)\b', caseSensitive: false),
  'burger': RegExp(r'\b(burgers?|sandwiches?|patties|patty|filled wraps?|bowls?|salads?|stacks?)\b', caseSensitive: false),
  'taco': RegExp(r'\b(tacos?|quesadillas?|fajitas?|burritos?|wraps?)\b', caseSensitive: false),
  'noodles': RegExp(r'\b(noodles?|pasta|ramen|spaghetti|penne|zoodles|macaroni|orzo)\b', caseSensitive: false),
  'mocktail': RegExp(r'\b(mocktails?|spritzers?|drinks?|beverages?|tea|latte|smoothie|juice)\b', caseSensitive: false),
  'pancake': RegExp(r'\b(pancakes?|hotcakes?|flapjacks?|waffles?|crepes?)\b', caseSensitive: false),
};

String? _inferSwapSourceFromNarrative(String narrative) {
  final introduction = narrative.split(RegExp(r'\bRecommended Swaps\b', caseSensitive: false)).first.toLowerCase();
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

/// Maximum cards returned per generation; keep usable partial results.
const int kSwapCardCount = 3;

final _sensitivityFoodMatchers = <String, RegExp>{
  'dairy': RegExp(
    r'\b(?<!dairy-)(?<!non-)(?<!dairy-free\s)(?<!coconut\s)(?<!almond\s)(?<!oat\s)(?<!soy\s)(?<!cashew\s)(?<!rice\s)(?<!hemp\s)(?<!nice\s)(?<!vegan\s)(?<!plant-based\s)(?:dairy|milk|cheese|yogurt|yoghurt|butter|cream|whey|casein|ghee|custard)\b',
    caseSensitive: false,
  ),
  'eggs': RegExp(r'\b(?<!egg-)(?<!no-)(?<!vegan\s)(?<!eggless\s)(?:eggs?|egg\s+yolks?|egg\s+whites?|mayonnaise|mayo|meringue)\b', caseSensitive: false),
  'gluten': RegExp(
    r'\b(?<!gluten-)(?<!wheat-)(?<!grain-)(?:wheat(?:\s+flour)?|barley|rye|seitan|semolina|spelt|farro|bulgur|couscous|malted?\s+barley|malt\s+extract|contains?\s+gluten|gluten[- ]containing)\b',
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
  'fast food': RegExp(r'\b(?<!fast-food-)(?:fast\s+food|drive[- ]through)\b', caseSensitive: false),
};

String? _matchingSensitivity(String text, List<String> sensitivities) {
  final matches = _matchingSensitivities(text, sensitivities);
  return matches.isEmpty ? null : matches.first;
}

List<String> _matchingSensitivities(String text, List<String> sensitivities) {
  final normalizedText = text.toLowerCase();
  final matches = <String>[];
  for (final sensitivity in sensitivities) {
    final normalizedSensitivity = sensitivity.trim().toLowerCase();
    final matcher = _sensitivityFoodMatchers[normalizedSensitivity];
    if (matcher != null && matcher.hasMatch(normalizedText)) {
      matches.add(sensitivity.trim());
    }
  }
  return matches;
}

void _sanitizeSensitiveStructuredClaims(Map<String, dynamic> scan, List<String> sensitivities) {
  if (sensitivities.isEmpty) return;

  final sensitivityNotes = <String>{};
  final rawIngredients = scan['ingredients'];
  if (rawIngredients is List) {
    for (final rawIngredient in rawIngredients) {
      if (rawIngredient is! Map) continue;
      final ingredient = Map<String, dynamic>.from(rawIngredient);
      final name = ingredient['name']?.toString().trim() ?? '';
      final sensitivity = _matchingSensitivity(name, sensitivities);
      if (sensitivity == null) continue;
      sensitivityNotes.add('$name may match your selected $sensitivity sensitivity. Check the full ingredients before eating.');
      ingredient['impact'] = 'May match your selected $sensitivity sensitivity; check the full ingredients before eating.';
      rawIngredients[rawIngredients.indexOf(rawIngredient)] = ingredient;
    }
  }

  if (sensitivityNotes.isEmpty) return;
  final notes = sensitivityNotes.toList(growable: false);
  final meal = ModelUtils.parseMap(scan['meal']);
  if (meal.isNotEmpty) {
    final existingNotes = meal['sensitivityNotes'] is List ? (meal['sensitivityNotes'] as List).map((value) => value.toString()).toList() : <String>[];
    meal['sensitivityNotes'] = {...existingNotes, ...notes}.toList();
    for (final key in ['workingWell', 'missingOrCouldAdd']) {
      final values = meal[key];
      if (values is List) {
        meal[key] = values.where((value) => _matchingSensitivity(value.toString(), sensitivities) == null).toList();
      }
    }
    scan['meal'] = meal;
  }

  final impacts = scan['impacts'];
  if (impacts is List) {
    scan['impacts'] = impacts.where((value) => _matchingSensitivity(value.toString(), sensitivities) == null).toList();
  }
  final insight = ModelUtils.parseMap(scan['insight']);
  for (final key in ['positives', 'personalizedInsights']) {
    final values = insight[key];
    if (values is List) {
      insight[key] = values.where((value) {
        final text = value is Map ? value.values.join(' ') : value.toString();
        return _matchingSensitivity(text, sensitivities) == null;
      }).toList();
    }
  }
  if (insight.isNotEmpty) scan['insight'] = insight;
  final impact = scan['impact']?.toString();
  if (impact != null && _matchingSensitivity(impact, sensitivities) != null) {
    scan['impact'] = notes.join(' ');
  }
}

String? _selectedCyclePhase(String? phase) {
  final value = phase?.trim();
  if (value == null || value.isEmpty || {'not specified', 'unknown', 'null', 'string'}.contains(value.toLowerCase())) {
    return null;
  }
  return value;
}

String _cyclePhaseKey(String value) => value.toLowerCase().replaceAll(RegExp(r'\bphase\b'), '').replaceAll(RegExp('[^a-z0-9]+'), ' ').trim();

bool _isGenericCycleInsight(String description) {
  final mentionsFoodOrNutrient = RegExp(
    r'\b(?:taco|tacos|beef|chicken|fish|salad|soup|egg|eggs|protein|fiber|carbs|carbohydrates|iron|magnesium|potassium|calcium|vitamin|vitamins|fat|fats|nutrients?|ingredients?|meal|dish|food|drink|drinks|beverage|beverages|hydrat(?:e|ing|ion)|antioxidants?|berries|berry|strawberry|strawberries|mint|fruit|fruits|water|tea|coffee|juice|smoothie)\b',
    caseSensitive: false,
  ).hasMatch(description);

  if (mentionsFoodOrNutrient) {
    return false;
  }

  const phase = r'(?:this|the|your)\s+(?:(?:menstrual|follicular|ovulatory|luteal)\s+)?phase';
  final namesCyclePhase = RegExp(
    r'\b(?:during|in|throughout)\s+(?:(?:this|the|your)\s+)?(?:menstrual|follicular|ovulatory|luteal)\s+phase\b|\bthis phase\b',
    caseSensitive: false,
  ).hasMatch(description);
  final assertsGenericCycleEffect =
      RegExp(
        r'\b(?:cravings?|bloating|mood changes?|energy levels?|fatigue|digestion|appetite)\b.{0,60}\b(?:can|may|could|often|typically|commonly)\b.{0,40}\b(?:heighten(?:ed|s)?|increase(?:d|s)?|peak(?:s|ed)?|fluctuat(?:e|es|ed|ing)|worsen(?:s|ed)?)\b',
        caseSensitive: false,
      ).hasMatch(description) ||
      RegExp(
        r'\b(?:heighten(?:ed|s)?|increase(?:d|s)?|peak(?:s|ed)?|fluctuat(?:e|es|ed|ing)|worsen(?:s|ed)?)\b.{0,60}\b(?:cravings?|bloating|mood changes?|energy levels?|fatigue|digestion|appetite)\b',
        caseSensitive: false,
      ).hasMatch(description);

  return (namesCyclePhase && assertsGenericCycleEffect) ||
      RegExp('\\b(?:beneficial|helpful|supportive)\\s+during\\s+$phase\\b', caseSensitive: false).hasMatch(description) ||
      RegExp(
        '\\b(?:can|may|could)\\s+(?:help\\s+)?(?:support|promote)\\s+(?:your\\s+)?(?:energy|mood|digestion|cravings|nutrient needs)\\b.*\\b(?:during|in)\\s+$phase\\b',
        caseSensitive: false,
      ).hasMatch(description) ||
      RegExp(
        '\\b(?:can|may|could|does|do)\\s+(?:provide|offer|bring|give)\\s+(?:some\\s+)?(?:comfort|energy|mood support|craving relief)\\b.*\\b(?:during|in)\\s+$phase\\b',
        caseSensitive: false,
      ).hasMatch(description) ||
      RegExp('\\b(?:comfort|comforting|comfort food)\\b.*\\b(?:during|in)\\s+$phase\\b', caseSensitive: false).hasMatch(description) ||
      (RegExp(r'\bno (?:specific|clear) (?:phase[- ]specific )?connection stands out\b', caseSensitive: false).hasMatch(description) &&
          RegExp(r'\b(?:may|can|could|supports?|helps?)\b', caseSensitive: false).hasMatch(description));
}

String _fallbackCycleInsightDescription(Map<String, dynamic> scanMap, String phase) {
  final meal = scanMap['meal'] is Map ? Map<String, dynamic>.from(scanMap['meal'] as Map) : <String, dynamic>{};
  final foodName = scanMap['productName']?.toString().trim();
  final mealSummary = meal['summary']?.toString().trim();
  final name = foodName?.isNotEmpty == true
      ? foodName!
      : mealSummary?.isNotEmpty == true
      ? mealSummary!
      : 'This meal';
  final nutrientLevels = ModelUtils.parseMap(scanMap['nutrientLevels']);
  final balance = ModelUtils.parseMap(meal['balance']);
  final observations = <String>[];

  if (nutrientLevels['sugars']?.toString().toLowerCase() == 'high') {
    observations.add('high in sugar');
  }
  if (balance['protein']?.toString().toLowerCase() == 'low') {
    observations.add('low in protein');
  }
  if (balance['fiber']?.toString().toLowerCase() == 'low') {
    observations.add('low in fiber');
  }

  final opening = 'During your $phase, $name can still fit into a varied eating pattern.';
  if (observations.isEmpty) {
    return '$opening The scan does not provide enough nutrition detail for a specific adjustment, so choose portions and pairings that feel right for you.';
  }

  final observationText = switch (observations.length) {
    1 => observations.single,
    2 => '${observations.first} and ${observations.last}',
    _ => '${observations.take(observations.length - 1).join(', ')}, and ${observations.last}',
  };
  final scanObservation = 'The nutrition estimate suggests this meal is $observationText.';
  final practicalNote = observations.any((item) => item == 'low in protein' || item == 'low in fiber')
      ? 'Pair it with a protein- or fiber-rich choice if that would feel satisfying.'
      : 'If you want, balance it with a meal that includes protein or fiber.';
  return '$opening $scanObservation $practicalNote';
}

bool swapConflictsWithSensitivities(ProductSwap swap, List<String> sensitivities) {
  // Filter against the alternative's identity and benefit tags. `badge` can
  // fall back to a broad category such as "dessert", which is not evidence
  // that the alternative contains sugar (and must not hide every dessert swap).
  // The subtitle/whyBetterOption may name the source food, so exclude them too.
  final targetFood = <String>[swap.title, ...swap.benefits];
  for (final value in targetFood) {
    final normalizedValue = value.toLowerCase();
    for (final sensitivity in sensitivities) {
      final matcher = _sensitivityFoodMatchers[sensitivity.trim().toLowerCase()];
      if (matcher == null) continue;
      for (final match in matcher.allMatches(normalizedValue)) {
        if (!_isNegatedSensitivityMention(normalizedValue, match)) return true;
      }
    }
  }
  return false;
}

bool _isNegatedSensitivityMention(String text, Match match) {
  final beforeStart = match.start > 32 ? match.start - 32 : 0;
  final afterEnd = match.end + 12 < text.length ? match.end + 12 : text.length;
  final prefix = text.substring(beforeStart, match.start);
  final suffix = text.substring(match.end, afterEnd);

  final isNegatedBefore = RegExp(r'\b(?:free\s+(?:from|of)|without|no|contains\s+no|(?:does\s+)?not\s+(?:contain(?:ing)?|include))\s*[-–—]?\s*$', caseSensitive: false).hasMatch(prefix);
  final isNegatedAfter = RegExp(r'^\s*[-–—]?\s*free\b', caseSensitive: false).hasMatch(suffix);

  return isNegatedBefore || isNegatedAfter;
}

String _appendSensitivityNote(String output, String note) {
  final heading = RegExp(r'^\s*(?:#{1,6}\s*)?(?:\*\*|__)?\s*one thing to consider\s*(?:\*\*|__)?\s*:?[ \t]*$', caseSensitive: false, multiLine: true).firstMatch(output);
  if (heading == null) {
    final nextHeading = RegExp(r'^\s*(?:#{1,6}\s+|\*\*[^*\n]+\*\*:?\s*$)', multiLine: true).firstMatch(output);
    if (nextHeading == null) return '$output\n\n**One thing to consider**\n\n$note';
    return '${output.substring(0, nextHeading.start)}**One thing to consider**\n\n$note\n\n${output.substring(nextHeading.start)}';
  }

  final content = output.substring(heading.end);
  final nextHeading = RegExp(r'^\s*(?:#{1,6}\s+|\*\*[^*\n]+\*\*:?\s*$)', multiLine: true).firstMatch(content);
  final end = nextHeading?.start ?? content.length;
  final current = content.substring(0, end).trim();
  final rest = nextHeading == null ? '' : content.substring(nextHeading.start);
  return '${output.substring(0, heading.end)}\n\n${current.isEmpty ? note : '$current\n\n$note'}${rest.isEmpty ? '' : '\n\n$rest'}';
}

String _removeSensitivePraiseFromWorkingWell(String output, List<String> sensitivities) {
  final heading = RegExp(r"""^\s*(?:#{1,6}\s*)?(?:\*\*|__)?\s*what[’']s working\s*(?:\*\*|__)?\s*:?[ \t]*$""", caseSensitive: false, multiLine: true).firstMatch(output);
  if (heading == null) return output;

  final section = output.substring(heading.end);
  final nextHeading = RegExp(r'^\s*(?:#{1,6}\s+|\*\*[^*\n]+\*\*:?\s*$)', multiLine: true).firstMatch(section);
  final end = nextHeading?.start ?? section.length;
  final body = section.substring(0, end);
  final paragraphs = body.split(RegExp(r'\n\s*\n'));
  final kept = <String>[];
  final notes = <String>[];

  for (final paragraph in paragraphs) {
    final item = RegExp(r'\*\*([^*\n]+)\*\*\s*:').firstMatch(paragraph);
    final title = item?.group(1)?.trim();
    final sensitivity = title == null ? _matchingSensitivity(paragraph, sensitivities) : _matchingSensitivity(title, sensitivities) ?? _matchingSensitivity(paragraph, sensitivities);
    if (sensitivity == null) {
      kept.add(paragraph);
      continue;
    }
    final itemLabel = title ?? 'ingredient';
    notes.add('The $itemLabel appears to match your selected $sensitivity sensitivity. Check its ingredients if you want to avoid it.');
  }

  if (notes.isEmpty) return output;
  final rewrittenSection = kept.where((paragraph) => paragraph.trim().isNotEmpty).join('\n\n');
  final remainder = nextHeading == null ? '' : section.substring(nextHeading.start);
  final withoutSensitivePraise = '${output.substring(0, heading.end)}\n\n$rewrittenSection${remainder.isEmpty ? '' : '\n\n$remainder'}';
  return _appendSensitivityNote(withoutSensitivePraise, notes.toSet().join(' '));
}

String _sanitizeSensitiveRecommendationProse(String output, List<String> sensitivities) {
  if (sensitivities.isEmpty) return output;
  final heading = RegExp(r'^\s*(?:#{1,6}\s*)?(?:\*\*|__)?\s*one thing to consider\s*(?:\*\*|__)?\s*:?[ \t]*$', caseSensitive: false, multiLine: true).firstMatch(output);
  if (heading == null) return output;

  final section = output.substring(heading.end);
  final nextHeading = RegExp(r'^\s*(?:#{1,6}\s+|\*\*[^*\n]+\*\*:?\s*$)', multiLine: true).firstMatch(section);
  final end = nextHeading?.start ?? section.length;
  final body = section.substring(0, end);
  final matched = _matchingSensitivities(body, sensitivities);
  if (matched.isEmpty) return output;

  // If the AI is ALREADY cautioning or warning about the sensitive ingredient in this section,
  // preserve the AI's natural, contextual explanation rather than replacing it with boilerplate.
  final isCaution = RegExp(r'\b(?:sensitivities|sensitivity|sensitive|avoid|avoiding|contribute|heavy|bloat|bloating|caution|allergic|not align|limit|reduce)\b', caseSensitive: false).hasMatch(body);

  if (isCaution) return output;

  final sensitivityLabel = matched.length == 1 ? '${matched.single.toLowerCase()} sensitivity' : '${matched.map((value) => value.toLowerCase()).join(' and ')} sensitivities';
  final replacement = 'That suggestion includes foods matching your selected $sensitivityLabel. Choose an option that avoids those ingredients.';
  final remainder = nextHeading == null ? '' : section.substring(nextHeading.start);
  return '${output.substring(0, heading.end)}\n\n$replacement${remainder.isEmpty ? '' : '\n\n$remainder'}';
}

final _hallucinatedSensitivityConflictPattern = RegExp(
  r'[^\n.]*\bconflicts?\s+with\s+your\s+active\b[^\n.]*(?:sensitivity|preference|exclusion)[^\n.]*\.?[ \t]*',
  caseSensitive: false,
);

bool _hasHallucinatedSensitivityConflict(String output, List<String> sensitivities) {
  for (final match in _hallucinatedSensitivityConflictPattern.allMatches(output)) {
    final sentence = match.group(0) ?? '';
    if (_matchingSensitivities(sentence, sensitivities).isEmpty) {
      return true;
    }
  }
  return false;
}

String _stripHallucinatedSensitivityConflicts(String output, List<String> sensitivities) {
  var changed = false;
  final cleaned = output.replaceAllMapped(_hallucinatedSensitivityConflictPattern, (match) {
    final sentence = match.group(0) ?? '';
    if (_matchingSensitivities(sentence, sensitivities).isEmpty) {
      changed = true;
      return '';
    }
    return sentence;
  });
  if (!changed) return output;
  return cleaned.replaceAll(RegExp(r'\n{3,}'), '\n\n').trim();
}

String _appendLinkedSymptomNote(String output, String? foodName, AIInsight? insight, List<BodyPattern> patterns) {
  if (foodName == null || foodName.trim().isEmpty) return output;

  final signals = NegativeFoodEvidence.collect(insight, additionalPatterns: patterns);
  final key = NegativeFoodEvidence.normalize(foodName);
  final signal = signals[key];

  if (signal == null || signal.occurrenceCount < 1 || signal.context.trim().isEmpty) {
    return output;
  }

  final count = signal.occurrenceCount;
  final symptoms = signal.context.trim();
  final cleanFood = signal.sourceName.trim().isNotEmpty ? signal.sourceName.trim() : foodName.trim();
  final note = 'In $count of your past logs, $symptoms ${count == 1 ? 'was' : 'were'} observed after meals containing $cleanFood.';

  final normalizedOutput = output.toLowerCase();
  if (normalizedOutput.contains(symptoms.toLowerCase()) && (normalizedOutput.contains('past log') || normalizedOutput.contains('previous log') || normalizedOutput.contains('observed'))) {
    return output;
  }

  return _appendSensitivityNote(output, note);
}

bool _isComponentOnlySwap(ProductSwap swap, {required String? sourceFoodName, required List<String> sourceComponents}) {
  if (sourceComponents.length < 2 || sourceFoodName?.trim().isNotEmpty != true) {
    return false;
  }
  final source = sourceFoodName!.trim().toLowerCase();
  final alternative = swap.toAlternative();
  final target = alternative.replaces?.trim().toLowerCase();
  final normalizedSource = source.replaceAll(RegExp('[^a-z0-9]+'), ' ').trim();
  final normalizedTarget = target?.replaceAll(RegExp('[^a-z0-9]+'), ' ').trim();
  if (normalizedTarget?.isNotEmpty == true && normalizedTarget != normalizedSource) {
    final replacesComponent = sourceComponents.any((component) {
      final normalizedComponent = component.toLowerCase().replaceAll(RegExp('[^a-z0-9]+'), ' ').trim();
      return normalizedComponent.isNotEmpty && normalizedTarget == normalizedComponent;
    });
    if (replacesComponent) return true;
  }

  final comparison = '${alternative.whyBetterOption ?? ''} ${swap.subtitle}';
  for (final component in sourceComponents) {
    final normalizedComponent = component.trim();
    if (normalizedComponent.length < 3 || normalizedComponent.toLowerCase() == source) continue;
    final escapedComponent = RegExp.escape(normalizedComponent);
    if (RegExp('\\b(?:compared to|compared with|instead of|in place of|replace(?:s|d)?|swap(?:ping)?(?: out)?)\\s+(?:the\\s+)?$escapedComponent\\b', caseSensitive: false).hasMatch(comparison)) {
      return true;
    }
  }
  return false;
}

String _sanitizeStatusBadge(String? badge, Map<String, dynamic> scanMap) {
  final score = ModelUtils.parseNum(scanMap['score']);
  final productName = (scanMap['productName'] ?? '').toString().toLowerCase();
  final impactType = (scanMap['impactType'] ?? '').toString().toLowerCase();
  final isTreatOrRefined = RegExp('pizza|burger|fries|dessert|cake|pastry|candy|ice cream|donut|cookie|sweet').hasMatch(productName);

  if (badge == null || badge.isEmpty) {
    if (score != null && score >= 75 && !isTreatOrRefined) {
      return 'Supportive food choice';
    } else if (isTreatOrRefined || (score != null && score < 50) || impactType == 'negative') {
      return 'Easy to balance';
    } else {
      return 'Good foundation for your meal';
    }
  }

  if (badge == 'Supportive food choice' && (isTreatOrRefined || (score != null && score < 70) || impactType == 'negative')) {
    return (score != null && score >= 50) ? 'Good foundation for your meal' : 'Easy to balance';
  }

  return badge;
}

List<CyclePairing> _fallbackCyclePairings(Map<String, dynamic> scanMap, String phase, List<String> sensitivities) {
  final phaseLower = phase.toLowerCase();
  final candidates = <CyclePairing>[];

  if (phaseLower.contains('menstrual')) {
    candidates.addAll(const [
      CyclePairing(food: 'Citrus & Berries', nutrient: 'Vitamin C & Antioxidants', reason: 'Boosts vitamin C intake to aid iron absorption during the Menstrual Phase.'),
      CyclePairing(food: 'Pumpkin Seeds', nutrient: 'Iron & Zinc', reason: 'Provides iron and zinc to replenish nutrients during menstruation.'),
      CyclePairing(food: 'Lemon Water', nutrient: 'Hydration', reason: 'Supports hydration and fluid balance during your Menstrual Phase.'),
    ]);
  } else if (phaseLower.contains('follicular')) {
    candidates.addAll(const [
      CyclePairing(food: 'Chia Seeds', nutrient: 'Fiber & Omega-3', reason: 'Supports balanced digestion and steady energy during the Follicular Phase.'),
      CyclePairing(food: 'Steamed Broccoli', nutrient: 'Fiber & Vitamin C', reason: 'Provides gut-friendly fiber and antioxidants.'),
      CyclePairing(food: 'Green Tea', nutrient: 'Antioxidants', reason: 'Offers light hydration and antioxidants.'),
    ]);
  } else if (phaseLower.contains('ovulatory')) {
    candidates.addAll(const [
      CyclePairing(food: 'Mixed Berries', nutrient: 'Antioxidants & Fiber', reason: 'Provides antioxidants and gut-friendly fiber during the Ovulatory Phase.'),
      CyclePairing(food: 'Avocado', nutrient: 'Healthy Fats', reason: 'Enhances nutrient absorption during your Ovulatory Phase.'),
      CyclePairing(food: 'Coconut Water', nutrient: 'Electrolytes', reason: 'Provides hydration and natural electrolytes.'),
    ]);
  } else {
    candidates.addAll(const [
      CyclePairing(food: 'Roasted Sweet Potato', nutrient: 'Complex Carbs & Fiber', reason: 'Helps manage cravings with steady energy during the Luteal Phase.'),
      CyclePairing(food: 'Pumpkin Seeds', nutrient: 'Magnesium & Zinc', reason: 'Provides magnesium to support mood and muscle comfort.'),
      CyclePairing(food: 'Herbal Tea', nutrient: 'Hydration', reason: 'Offers calming hydration for evening balance.'),
    ]);
  }

  return candidates
      .where((pairing) {
        final text = '${pairing.food} ${pairing.nutrient} ${pairing.reason}';
        return _matchingSensitivities(text, sensitivities).isEmpty;
      })
      .take(3)
      .toList();
}

void _normalizeCycleInsight(Map<String, dynamic> scanMap, String? selectedPhase, {List<String> userSensitivities = const []}) {
  final rawInsight = scanMap['cycleInsight'];
  if (rawInsight == null || rawInsight is! Map) {
    scanMap['cycleInsight'] = null;
    return;
  }
  final existing = Map<String, dynamic>.from(rawInsight);
  if (existing.isEmpty) {
    scanMap['cycleInsight'] = null;
    return;
  }

  final activePhase = _selectedCyclePhase(selectedPhase);

  String? clean(Object? value) {
    final text = value?.toString().trim();
    if (text == null || text.isEmpty || {'string', 'null', 'unknown'}.contains(text.toLowerCase())) return null;
    return text;
  }

  final rawTags = existing['tags'];
  final tags = rawTags is List
      ? rawTags.where((tag) => tag is Map && tag.values.every((value) => value?.toString().toLowerCase() != 'string')).map((t) => CycleTag.fromMap(Map<String, dynamic>.from(t as Map))).toList()
      : <CycleTag>[];

  if (activePhase != null) {
    final responsePhase = clean(existing['phase']);
    final matchesSelectedPhase = responsePhase != null && _cyclePhaseKey(responsePhase) == _cyclePhaseKey(activePhase);
    final responseDescription = clean(existing['description']);
    final hasSpecificDescription = matchesSelectedPhase && responseDescription != null && !_isGenericCycleInsight(responseDescription);
    final description = hasSpecificDescription ? responseDescription : _fallbackCycleInsightDescription(scanMap, activePhase);
    final statusBadge = _sanitizeStatusBadge(clean(existing['statusBadge']), scanMap);
    final foodTitle = scanMap['productName']?.toString().trim();
    final headline =
        clean(existing['headline']) ??
        (foodTitle?.isNotEmpty == true && foodTitle!.toLowerCase() != 'meal scan' ? '$foodTitle during your $activePhase.' : 'Nutrient-focused choices for your $activePhase.');

    final rawPairings = existing['pairings'];
    var pairingsList = rawPairings is List
        ? rawPairings
              .whereType<Map>()
              .map((e) => CyclePairing.fromMap(Map<String, dynamic>.from(e)))
              .where((p) => _matchingSensitivities('${p.food} ${p.nutrient} ${p.reason}', userSensitivities).isEmpty)
              .toList()
        : <CyclePairing>[];

    if (pairingsList.isEmpty && rawPairings == null) {
      pairingsList = _fallbackCyclePairings(scanMap, activePhase, userSensitivities);
    }

    final cycleInsight = CycleInsight(
      phase: activePhase,
      description: description,
      statusBadge: statusBadge,
      headline: headline,
      pairings: pairingsList,
      gutGoodTake: clean(existing['gutGoodTake']),
      tags: hasSpecificDescription ? tags : const [],
    );
    scanMap['cycleInsight'] = cycleInsight.toMap();
    return;
  }

  if (existing.isEmpty) {
    scanMap['cycleInsight'] = null;
    return;
  }
  for (final key in ['phase', 'description']) {
    existing[key] = clean(existing[key]);
  }
  existing['tags'] = tags;
  if (existing['phase'] == null && existing['description'] == null && tags.isEmpty) {
    scanMap['cycleInsight'] = null;
  } else {
    scanMap['cycleInsight'] = existing;
  }
}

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
  List<String> sourceComponents = const [],
  bool requireCompleteMealSwap = false,
  bool isFoodPhoto = false,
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
    final source = (sourceName.isNotEmpty ? sourceName : replaces ?? '').toLowerCase();
    // Keep suggestions in the source's recognizable dish family. Mixed
    // platters retain component swaps; breakfast griddle foods should not drift
    // into unrelated savory meals such as burgers.
    final isPlatter = RegExp(r'\b(platter|spread|assortment)\b').hasMatch(source);
    String? familyFor(String value) => _swapSourceFamilies.entries.where((entry) => entry.value.hasMatch(value)).firstOrNull?.key;
    final sourceFamily = familyFor(source);
    if (!isPlatter) {
      final family = sourceFamily == null ? null : _swapSourceFamilies[sourceFamily];
      if (family != null && !family.hasMatch(name)) continue;
    }
    final matches = fallback.where((candidate) => (swap.barcode?.isNotEmpty == true && candidate.barcode == swap.barcode) || candidate.title.trim().toLowerCase() == name);
    final product = matches.isEmpty ? null : matches.first;
    final details = swap.toAlternative();
    final normalizedSourceName = sourceName.toLowerCase().replaceAll(RegExp('[^a-z0-9]+'), ' ').trim();
    final normalizedReplaces = details.replaces?.toLowerCase().replaceAll(RegExp('[^a-z0-9]+'), ' ').trim();
    if (requireCompleteMealSwap &&
        ((normalizedReplaces?.isNotEmpty == true && normalizedReplaces != normalizedSourceName) || _isComponentOnlySwap(swap, sourceFoodName: sourceName, sourceComponents: sourceComponents))) {
      continue;
    }
    final unsupportedClaim = RegExp(
      r'\b(?:higher|lower|fewer|less|more|reduced?|increased?|decreased?|high|low)\s+'
      r'(?:(?:in|of|added|total|saturated|dietary)\s+)*'
      r'(?:calories?|kcal|protein|fib(?:er|re)|carbs?|carbohydrates?|fat|saturated fat|sugar|sodium|salt|glycemic index)\b'
      r'|\b(?:calories?|kcal|protein|fib(?:er|re)|carbs?|carbohydrates?|fat|saturated fat|sugar|sodium|salt|glycemic index)\s+'
      r'(?:(?:is|are)\s+)?(?:higher|lower|fewer|less|more|reduced?|increased?|decreased?|high|low)\b'
      r'|\b(?:omega[- ]?3|vitamins?|minerals?|nutrients?|nutritious|healthy fats|antioxidants?|probiotics?|muscle recovery|heart health|sustained energy|easier (?:to digest|digestion)|reliev\w*|prevent\w*|treat\w*)\b',
      caseSensitive: false,
    );
    final hasUnsupportedComparison = product == null && unsupportedClaim.hasMatch('${swap.subtitle} ${details.whyBetterOption ?? ''}');
    // Keep an otherwise suitable complete-dish swap when the model adds an
    // unverified nutrition/health comparison. Remove the claim instead of
    // discarding the whole card, so valid partial results still reach chat
    // and scan-result screens without presenting unsupported benefits.
    final cardBenefitTitles = (details.benefits.isNotEmpty ? details.benefits.map((b) => b.title) : details.benefitTags)
        .map((tag) => tag.trim())
        .where((tag) => tag.isNotEmpty && tag.toLowerCase() != 'string' && (product != null || !unsupportedClaim.hasMatch(tag)))
        .toSet()
        .take(3)
        .toList();
    final targetSource = sourceName.isNotEmpty ? sourceName : (details.replaces?.trim().isNotEmpty == true ? details.replaces!.trim() : 'the original meal');
    final rawSubtitle = swap.subtitle.trim();
    final rawWhyBetter = details.whyBetterOption?.trim() ?? '';
    final safeReason = rawSubtitle.isNotEmpty ? rawSubtitle : (rawWhyBetter.isNotEmpty ? rawWhyBetter : 'A complete ${swap.title} alternative to $targetSource.');
    // Strip any legacy/detail-only fields from model output before it reaches
    // chat, scan history, or the swap recommendation cache. Those fields are
    // generated only by GenerateSwapDetailUseCase when a detail screen opens.
    final productNutrition = product?.toAlternative().nutrition;
    final isExplicitEstimate = details.nutrition.hasData && (details.nutrition.basis?.toLowerCase().contains('estimate') == true || details.nutrition.basis?.toLowerCase().contains('typical') == true);
    final effectiveNutrition = (productNutrition?.hasData == true ? productNutrition : null) ?? (isExplicitEstimate ? details.nutrition : null);
    final hasAlternative =
        swap.alternative != null ||
        product != null ||
        (details.benefits.isNotEmpty && !requireCompleteMealSwap) ||
        effectiveNutrition?.hasData == true ||
        (details.replaces != null && details.whyBetterOption != null);
    final resolvedBadge = (details.badge?.trim().isNotEmpty == true ? details.badge!.trim() : product?.badge) ?? (swap.badge?.trim().isNotEmpty == true ? swap.badge!.trim() : null);
    final map = <String, dynamic>{
      ...details.toCardMap(),
      if (effectiveNutrition?.hasData == true) 'nutrition': effectiveNutrition!.toMap(),
      if (details.benefits.isNotEmpty && !hasUnsupportedComparison && (!isFoodPhoto || product != null)) 'structuredBenefits': details.benefits.map((b) => b.toMap()).toList(),
      'title': product?.title ?? swap.title,
      'replaces': sourceName.isNotEmpty && !isPlatter ? sourceName : (details.replaces?.trim().isNotEmpty == true ? details.replaces : sourceName),
      'reason': safeReason,
      'subtitle': safeReason,
      // Keep the AI's card-specific comparison so Swap It can show the
      // intended source-vs-swap description instead of the generic fallback.
      'whyBetterOption': rawWhyBetter.isNotEmpty ? rawWhyBetter : safeReason,
      'tag': details.tag?.trim().isNotEmpty == true ? details.tag! : 'TRY THIS',
      'impactLevel': product == null ? 'unknown' : details.impactLevel,
      'barcode': product?.barcode,
      'nutriscore': product?.nutriscore,
      'imageUrl': product?.imageUrl,
      'benefitTags': cardBenefitTitles,
    };
    if (resolvedBadge?.isNotEmpty == true) {
      map['badge'] = resolvedBadge;
      map['category'] = resolvedBadge;
    } else {
      map
        ..remove('badge')
        ..remove('category');
    }
    if (hasAlternative) {
      map['name'] = product?.title ?? swap.title;
    } else {
      map.remove('name');
    }
    swap = ProductSwap.fromMap(map);
    final resolvedName = swap.title.trim().toLowerCase();
    final code = swap.barcode?.trim();
    if (names.contains(resolvedName) || (code?.isNotEmpty == true && barcodes.contains(code))) {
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
  static void _markUnsupportedModelZero(Map<String, dynamic> scanMap, {String? source}) {
    final category = scanMap['category']?.toString().toLowerCase();
    final isBarcode = source?.toUpperCase().contains('BARCODE') == true || scanMap['barcode']?.toString().trim().isNotEmpty == true;
    final isFood = category == 'food' || category == 'meal' || category == 'product' || isBarcode || source?.toUpperCase() == 'FOOD';
    if (ModelUtils.tryParseScore(scanMap['score']) == 0 && isFood) {
      scanMap['scoreAvailable'] = false;
    }
  }

  static double? _validFieldConfidence(Object? raw) {
    final value = ModelUtils.parseNum(raw)?.toDouble();
    return value != null && value.isFinite && value >= 0 && value <= 1 ? value : null;
  }

  static List<String> photoDetailIssues(AiAnalysisResult result) {
    if (result.verdict == Verdict.nonFood || result.verdict == Verdict.uncertain) {
      return const [];
    }
    final scan = result.scan;
    if (scan == null) return const ['Missing scan object.'];
    return [
      if (scan.ingredients.isEmpty) 'Missing visible food components in scan.ingredients.',
      if (scan.nutrients == null || scan.nutrients!.toMap().values.every((value) => value == null))
        'Missing nutrition estimate: estimate the pictured portion when identifiable, or specify a typical-serving assumption.',
      if (!{'identification', 'components', 'portion', 'nutrition'}.every(scan.confidenceByField.containsKey))
        'Missing field-level confidence for food identification, visible components, portion, and nutrition.',
      if (AiResponseValidator.hasNarrativeNutritionMismatch(scan, result.text))
        'A numeric nutrition claim in the narrative does not match the structured nutrient value; correct both to the same estimate and basis.',
      if (scan.rawData?['insight'] is! Map || (scan.rawData!['insight'] as Map).isEmpty) 'Missing insight object with specific positives, meaningful concerns, and nutrition observations.',
      if ((result.metadata['discardedSwapCount'] as num? ?? 0) > 0)
        'Some swaps were discarded: provide complete alternatives to the scanned dish, not additions or toppings, and omit unsupported nutrient comparisons.',
    ];
  }

  /// Checks the fields that power the scan result's Impact, NOVA, Barrier,
  /// and Food Type metrics. Barrier is derived from the score; the other
  /// values must survive parsing from the structured scan payload.
  static List<String> scanMetricIssues(AiAnalysisResult result) {
    if (result.verdict == Verdict.nonFood || result.verdict == Verdict.uncertain) {
      return const [];
    }
    final scan = result.scan;
    if (scan == null) return const ['Missing scan object.'];
    if (scan.category != null && scan.category != 'food' && scan.category != 'meal') {
      return const [];
    }

    final rawScan = scan.rawData?['scan'];
    final rawImpactType = rawScan is Map ? rawScan['impactType']?.toString().trim().toLowerCase() : null;
    const validImpactTypes = {'positive', 'neutral', 'negative'};

    return [
      if (rawScan is! Map || !validImpactTypes.contains(rawImpactType)) 'Missing or invalid scan.impactType.',
      if (scan.novaGroup == null) 'Missing scan.novaGroup classification.',
      if (scan.foodType.trim().isEmpty) 'Missing specific scan.foodType.',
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
    String? cyclePhase,
    String? expectedIntent,
    List<String> userSensitivities = const [],
    AIInsight? insight,
    List<BodyPattern> patterns = const [],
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
    final hasSymptomTag = RegExp(r'\[(GUTGOOD_DATA|SYMPTOM|SYMPTOM_CONTEXT)\]', caseSensitive: false).hasMatch(text);

    // --- STEP 1: PARSING NEW UNIFIED DATA BLOCK ---
    final lowerText = text.toLowerCase();
    const unifiedTag = 'gutgood_data';
    const startTag = '[$unifiedTag]';
    const endTag = '[/$unifiedTag]';

    final tagIndex = lowerText.indexOf(startTag);
    Map<String, dynamic>? decoded;
    var isLabelOrMenuScan = false;

    if (tagIndex != -1) {
      final endTagIndex = lowerText.indexOf(endTag, tagIndex + startTag.length);
      final isClosed = endTagIndex != -1;
      final content = isClosed ? text.substring(tagIndex + startTag.length, endTagIndex) : text.substring(tagIndex + startTag.length);

      try {
        final jsonStr = ModelUtils.extractJson(content);
        if (jsonStr != null) {
          decoded = jsonDecode(jsonStr) as Map<String, dynamic>;
        }
      } catch (e) {
        if (isFinal) {
          AppLogger.warning('ProcessChatTagUseCase: Failed to parse unified data', error: e);
        }
      }
    } else if (!RegExp(r'\[(INTENT|SYMPTOM|SYMPTOM_CONTEXT|MEAL|SCAN|SWAPS|SCAN_CONTEXT|SWAPS_CONTEXT|SWAP_CONTEXT)\]', caseSensitive: false).hasMatch(text)) {
      // 🚀 ROBUST FALLBACK: If no tags are found, attempt to parse the entire text as JSON.
      // This handles cases where the AI is forced into JSON mode or ignores instructions.
      try {
        final jsonStr = ModelUtils.extractJson(text);
        if (jsonStr != null) {
          final rawDecoded = jsonDecode(jsonStr);
          if (rawDecoded is Map<String, dynamic>) {
            // Check if it's a flat scan object or a unified block
            if (rawDecoded.containsKey('scan') || rawDecoded.containsKey('intent')) {
              decoded = rawDecoded;
            } else if (rawDecoded.containsKey('productName') || rawDecoded.containsKey('score')) {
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
        final rawDetectedMode = (decoded['image_mode'] ?? imageMode ?? '').toString().toUpperCase();
        final rawScanCategory = (scanMap['category'] ?? '').toString().toUpperCase();
        final rawScanSource = (scanMap['source'] ?? source ?? '').toString().toUpperCase();
        final isModelLabelOrMenu =
            rawDetectedMode.contains('LABEL') ||
            rawDetectedMode.contains('MENU') ||
            rawDetectedMode.contains('INGREDIENT') ||
            rawScanCategory.contains('LABEL') ||
            rawScanCategory.contains('MENU') ||
            rawScanSource.contains('LABEL') ||
            rawScanSource.contains('MENU');

        // UNKNOWN is a fallback value, not a trustworthy UI mode. Gallery
        // uploads arrive through this path; keep the model's visually
        // detected label/menu mode instead of overwriting it with UNKNOWN or FOOD.
        if (!isModelLabelOrMenu && trustedMode != ImageMode.unknown && ImageMode.all.contains(trustedMode)) {
          imageMode = trustedMode;
          decoded['image_mode'] = trustedMode;
        }

        final isLabelOrMenuSignal = isModelLabelOrMenu;

        if (isLabelOrMenuSignal) {
          decoded.remove('meal');
          scanMap.remove('meal');
          decoded['swaps'] = <Map<String, dynamic>>[];
          scanMap['consumed'] = null;
          scanMap['score'] = null;
          scanMap['scoreAvailable'] = false;
          if (rawDetectedMode.contains('MENU') || rawScanCategory.contains('MENU') || rawScanSource.contains('MENU')) {
            imageMode = ImageMode.restaurantMenu;
            scanMap['category'] = 'menu';
          } else {
            imageMode = ImageMode.ingredientsLabel;
            scanMap['category'] = 'label';
          }
        }

        final isFoodPhoto = !isLabelOrMenuSignal && imageMode?.toUpperCase() == ImageMode.food;

        final rawAllergens = scanMap['allergens']?.toString().trim();
        if (rawAllergens != null &&
            (rawAllergens.contains('Common major allergens') || rawAllergens.toLowerCase().contains('implied by') || rawAllergens.contains('cereals containing gluten, crustaceans'))) {
          scanMap['allergens'] = null;
        }

        final rawFoodType = scanMap['foodType']?.toString().trim();
        if (rawFoodType == null || rawFoodType.isEmpty || {'string', 'null', 'unknown'}.contains(rawFoodType.toLowerCase())) {
          final mealType = (decoded['meal'] is Map ? (decoded['meal'] as Map)['mealType'] : null)?.toString().trim();
          if (mealType != null && mealType.isNotEmpty && !{'string', 'null', 'unknown'}.contains(mealType.toLowerCase())) {
            scanMap['foodType'] = mealType;
          } else if (scanMap['productName'] != null && scanMap['productName'].toString().trim().isNotEmpty) {
            scanMap['foodType'] = scanMap['productName'];
          }
        }

        // Fix AI hallucinated 'non_food' verdict for food photo scans
        final currentVerdict = decoded['verdict']?.toString().toLowerCase();
        final scanCategory = scanMap['category']?.toString().toLowerCase();
        if (currentVerdict == 'non_food' && (isFoodPhoto || scanCategory == 'food' || scanCategory == 'meal')) {
          decoded['verdict'] = 'food';
          verdict = 'food';
        }

        if (isFoodPhoto) {
          // A plated-food photo cannot establish label-only facts or package data.
          scanMap['category'] = 'meal';
          // Consumption must come from the user's confirmation control, never
          // from the model's guess based on an uploaded food image.
          scanMap['consumed'] = null;
          for (final key in ['additives', 'servingsPerPack', 'portionEaten', 'nutriscore', 'barcode', 'allergens']) {
            scanMap[key] = null;
          }
          scanMap['additiveItems'] = <String>[];
          scanMap['brand'] = '';
          if (!(userText?.toLowerCase().contains('organic') ?? false)) {
            scanMap['isOrganic'] = null;
          }
          final mealItems = decoded['meal'] is Map ? (decoded['meal'] as Map)['items'] : null;
          if ((scanMap['ingredients'] is! List || (scanMap['ingredients'] as List).isEmpty) && mealItems is List) {
            scanMap['ingredients'] = mealItems
                .whereType<Map>()
                .where((item) => item['name']?.toString().trim().isNotEmpty == true && item['name']?.toString().toLowerCase() != scanMap['productName']?.toString().toLowerCase())
                .map((item) => {'name': item['name'], 'impact': 'Identified in photo; recipe not verified.', 'confidence': item['confidence']})
                .toList();
          }
          final seeingMatch = RegExp(r"I[’']m seeing \*\*([^*]+)\*\*", caseSensitive: false).firstMatch(text);
          if (seeingMatch != null) {
            final itemsStr = seeingMatch.group(1);
            if (itemsStr != null && itemsStr.trim().isNotEmpty) {
              final parsedProseItems = itemsStr.split('+').map((e) => e.replaceAll(RegExp(r'\.$'), '').trim()).where((e) => e.isNotEmpty).toList();
              final existingNames = (scanMap['ingredients'] is List) ? (scanMap['ingredients'] as List).whereType<Map>().map((ing) => ing['name']?.toString().toLowerCase()).toSet() : <String>{};
              for (final item in parsedProseItems) {
                if (!existingNames.contains(item.toLowerCase()) && item.toLowerCase() != scanMap['productName']?.toString().toLowerCase()) {
                  if (scanMap['ingredients'] is! List) scanMap['ingredients'] = [];
                  (scanMap['ingredients'] as List).add({'name': item, 'impact': 'Identified in photo.', 'confidence': 1.0});
                  existingNames.add(item.toLowerCase());
                }
              }
            }
          }
          final photoIngredients = scanMap['ingredients'];
          if (photoIngredients is List) {
            scanMap['ingredients'] = photoIngredients
                .whereType<Map>()
                .where((ingredient) {
                  final name = ingredient['name']?.toString().toLowerCase() ?? '';
                  final hiddenClaim = RegExp('whole wheat|whole grain|organic|gluten.free').hasMatch(name);
                  return !hiddenClaim || (userText?.toLowerCase().contains(name) ?? false);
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
            if (type != null && !(userText?.toLowerCase().contains(type) ?? false)) {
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
          const nutrientFields = {'calories', 'fat', 'saturatedFat', 'carbs', 'sugars', 'fiber', 'proteins', 'salt'};
          final cleanNutrients = <String, dynamic>{};
          for (final field in nutrientFields) {
            final value = ModelUtils.parseNum(nutrients[field]);
            if (value != null && value.isFinite && value >= 0) {
              cleanNutrients[field] = value;
            }
          }
          final fieldConfidence = ModelUtils.parseMap(scanMap['confidenceByField']);
          final basis = scanMap['nutritionBasis']?.toString();
          final serving = scanMap['servingSize']?.toString().trim();
          // The restored legacy prompt schema predates nutritionBasis. Its
          // type rules define scan.nutrients per serving, so preserve those
          // estimates instead of dropping them when the basis key is absent.
          final resolvedBasis = basis ?? (!scanMap.containsKey('nutritionBasis') && cleanNutrients.isNotEmpty ? (serving?.isNotEmpty == true ? 'per_serving' : 'pictured_portion') : null);
          // Confidence describes uncertainty; it must not erase valid model
          // estimates from the user's scan result. Keep estimates when their
          // values and serving basis are valid, and preserve confidence below.
          if (resolvedBasis == 'pictured_portion' && cleanNutrients.isNotEmpty) {
            scanMap['nutritionBasis'] = resolvedBasis;
            scanMap['servingSize'] = null;
            scanMap['nutrients'] = cleanNutrients;
          } else if (resolvedBasis == 'per_serving' && serving?.isNotEmpty == true && cleanNutrients.isNotEmpty) {
            scanMap['nutritionBasis'] = resolvedBasis;
            scanMap['servingSize'] = serving!.startsWith('Estimated typical serving:') ? serving : 'Estimated typical serving: $serving';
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
          if (scanMap['scoreAvailable'] != false && cleanLevels.length < 4) {
            final inferred = _inferNutrientLevelsFromScanMap(scanMap);
            for (final key in ['sugars', 'salt', 'fat', 'saturated-fat']) {
              cleanLevels[key] ??= inferred[key] ?? 'unknown';
            }
          }
          scanMap['nutrientLevels'] = cleanLevels;
          const confidenceFields = {'identification', 'components', 'portion', 'nutrition'};
          scanMap['confidenceByField'] = {
            for (final field in confidenceFields)
              if (fieldConfidence.containsKey(field)) field: _validFieldConfidence(fieldConfidence[field]),
          };
        }
        _normalizeCycleInsight(scanMap, cyclePhase, userSensitivities: userSensitivities);
        if (decoded['menu'] != null) {
          scanMap['menu'] = decoded['menu'];
        }
        // The layered insight (positives / ranked concerns / nutrition /
        // personalised / warnings) lives as a sibling of "scan" in the unified
        // block, so fold it in here — the scan model can't see it otherwise.
        if (decoded['insight'] != null) {
          scanMap['insight'] = decoded['insight'];
        }
        _sanitizeSensitiveStructuredClaims(scanMap, userSensitivities);
        if (scanMap['meal'] is Map) {
          decoded['meal'] = scanMap['meal'];
        }
        _markUnsupportedModelZero(scanMap, source: source);
        // 🚀 Professional ID Mapping: Ensure the scanId used in Firestore (convention: msgId_scan)
        // is attached to the model so hydration works correctly when viewing full reports.
        // We also pass 'decoded' as rawData so all context (meal strategy, etc.) is preserved.
        final displayText = stripAiStructuredDataForDisplay(text);
        if (_hasHallucinatedSensitivityConflict(displayText, userSensitivities) && scanMap['impactType']?.toString().toLowerCase() == 'negative') {
          final score = (scanMap['score'] as num?)?.toInt();
          final nova = (scanMap['novaGroup'] as num?)?.toInt();
          final ingredients = scanMap['ingredients'] is List ? (scanMap['ingredients'] as List).whereType<Map>().map((e) => e['name']?.toString() ?? '').toList() : const <String>[];
          final hasActualMatch = ingredients.any((name) => _matchingSensitivity(name, userSensitivities) != null);
          if (!hasActualMatch && score != null && score >= 70 && (nova == null || nova <= 3)) {
            scanMap['impactType'] = 'neutral';
          }
        }
        final rawData = Map<String, dynamic>.from(decoded)..['scan'] = scanMap;
        scanData = ScanResult.fromMap(scanMap).copyWith(
          source: imageMode ?? source,
          userImageUrl: imageUrl,
          chatMessageId: chatMessageId,
          scanId: chatMessageId != null ? '${chatMessageId}_scan' : null,
          rawData: rawData,
          summary: displayText.isNotEmpty ? displayText : null,
          promptVersion: promptVersion,
        );

        final cleanName = scanData.productName.trim();
        if (cleanName.isEmpty || cleanName.toLowerCase() == 'meal scan' || cleanName.toLowerCase() == 'string|null' || cleanName.toLowerCase() == 'string') {
          final foodType = scanData.foodType.trim();
          final ingredientNames = scanData.ingredients.map((i) => i.name.trim()).where((n) => n.isNotEmpty).take(3).join(', ');
          final inferredName = foodType.isNotEmpty ? foodType : (ingredientNames.isNotEmpty ? ingredientNames : 'Meal Scan');
          scanData = scanData.copyWith(productName: inferredName);
        }

        final isLabelOrMenu =
            (scanData.category?.toLowerCase().contains('label') ?? false) ||
            (scanData.category?.toLowerCase().contains('menu') ?? false) ||
            (scanData.source?.toLowerCase().contains('label') ?? false) ||
            (scanData.source?.toLowerCase().contains('menu') ?? false);
        if (!isLabelOrMenu && !scanData.scoreAvailable) {
          const scoreService = ScannerScoreService();
          final scoredScan = scoreService.applyEngineScore(scanData, deferToModelWhenNoData: true);
          if (scoredScan.scoreAvailable) {
            scanData = scoredScan;
          }
        }
      }

      if (decoded['menu'] != null && decoded['menu'] is Map<String, dynamic>) {
        menuData = decoded['menu'];
      } else if (intent == 'menu_analysis' || source == 'menu') {
        // Support unified format where menu items are in 'scan' and strategy is in 'meal'
        menuData = decoded;
      }

      final resolvedMode = (imageMode ?? scanData?.category ?? source ?? '').toUpperCase();
      final resolvedCategory = (scanData?.category ?? '').toUpperCase();
      final resolvedIntent = (intent ?? '').toUpperCase();
      isLabelOrMenuScan =
          resolvedMode.contains('LABEL') ||
          resolvedMode.contains('MENU') ||
          resolvedCategory.contains('LABEL') ||
          resolvedCategory.contains('MENU') ||
          resolvedMode.contains('PACKAGED_PRODUCT') ||
          resolvedIntent.contains('LABEL') ||
          resolvedIntent.contains('MENU') ||
          resolvedIntent.contains('INGREDIENT') ||
          (scanData != null && (scanData.isLabelScan || scanData.isMenuScan));

      if (decoded['meal'] != null && decoded['meal'] is Map<String, dynamic> && !isLabelOrMenuScan) {
        if (scanData == null) {
          mealLog = MealLog.fromMap({...decoded['meal'], 'photoUrl': imageUrl, 'chatMessageId': chatMessageId}).copyWith(source: source ?? 'chat', promptVersion: promptVersion);
        }
      }

      final rawSymptoms = decoded['symptoms'] ?? decoded['items'] ?? decoded['symptom'];
      if (rawSymptoms != null) {
        if (rawSymptoms is List) {
          for (final s in rawSymptoms) {
            if (s is Map) {
              final map = Map<String, dynamic>.from(s);
              symptomLogs.add(SymptomLog.fromMap({...map, 'chatMessageId': chatMessageId}).copyWith(source: source ?? 'chat', provenance: RecordProvenance.aiExtracted, promptVersion: promptVersion));
            } else if (s != null && s.toString().trim().isNotEmpty) {
              symptomLogs.add(
                SymptomLog(
                  symptom: s.toString().trim(),
                  chatMessageId: chatMessageId,
                  createdAt: DateTime.now(),
                  source: source ?? 'chat',
                  provenance: RecordProvenance.aiExtracted,
                  promptVersion: promptVersion,
                ),
              );
            }
          }
        } else if (rawSymptoms is Map) {
          final map = Map<String, dynamic>.from(rawSymptoms);
          symptomLogs.add(SymptomLog.fromMap({...map, 'chatMessageId': chatMessageId}).copyWith(source: source ?? 'chat', provenance: RecordProvenance.aiExtracted, promptVersion: promptVersion));
        } else if (rawSymptoms is String && rawSymptoms.trim().isNotEmpty) {
          symptomLogs.add(
            SymptomLog(
              symptom: rawSymptoms.trim(),
              chatMessageId: chatMessageId,
              createdAt: DateTime.now(),
              source: source ?? 'chat',
              provenance: RecordProvenance.aiExtracted,
              promptVersion: promptVersion,
            ),
          );
        }
      }

      if (decoded['swaps'] != null && decoded['swaps'] is List) {
        swapsList = ModelUtils.parseModelList<ProductSwap>(decoded['swaps'], ProductSwap.fromMap);
      }

      if (decoded['metadata'] != null && decoded['metadata'] is Map<String, dynamic>) {
        metadata.addAll(decoded['metadata']);
      }
    }

    // 🚀 Fallback Legacy Tag Parsing: Handles [SWAP_CONTEXT] / [SWAPS_CONTEXT] if emitted by AI
    if (swapsList.isEmpty) {
      final legacySwapMatch = RegExp(r'\[(?:SWAP_CONTEXT|SWAPS_CONTEXT|SWAP|SWAPS)\](.*?)\[\/(?:SWAP_CONTEXT|SWAPS_CONTEXT|SWAP|SWAPS)\]', caseSensitive: false, dotAll: true).firstMatch(text);
      if (legacySwapMatch != null) {
        final content = legacySwapMatch.group(1)?.trim();
        if (content != null && content.isNotEmpty) {
          try {
            var jsonStr = ModelUtils.extractJson(content);
            jsonStr ??= ModelUtils.extractJson(_unescapeJsonQuotes(content));
            if (jsonStr != null) {
              final decodedLegacy = jsonDecode(jsonStr);
              final rawItems = decodedLegacy is Map ? (decodedLegacy['items'] ?? decodedLegacy['swaps']) : decodedLegacy;
              if (rawItems is List) {
                swapsList = ModelUtils.parseModelList<ProductSwap>(rawItems, ProductSwap.fromMap);
              }
            }
          } catch (_) {}
        }
      }
    }

    // Conversational turns (meal ideas, general chat, food questions, weight support)
    // without a user-uploaded image or barcode scan must not create scan result
    // cards, meal logs, or fake product records from model-invented tags.
    final expectedNoFoodRecordIntent = expectedIntent?.trim().toUpperCase();
    const conversationalNoFoodRecordIntents = {
      UserIntent.mealPlanning,
      UserIntent.generalFoodQuestion,
      UserIntent.generalChat,
      UserIntent.weightSupport,
      UserIntent.nutritionAnalysis,
      UserIntent.productIdentification,
    };

    final isConversationalNoImageTurn = imageUrl?.trim().isNotEmpty != true;
    final isExplicitSwapRequest = userText != null && RegExp(r'\b(swap|swaps|alternative|alternatives)\b', caseSensitive: false).hasMatch(userText);

    if (isConversationalNoImageTurn &&
        !isExplicitSwapRequest &&
        (conversationalNoFoodRecordIntents.contains(expectedNoFoodRecordIntent) || conversationalNoFoodRecordIntents.contains(intent?.toUpperCase()))) {
      intent = expectedNoFoodRecordIntent ?? intent;
      imageMode = null;
      scanData = null;
      mealLog = null;
      if (swapsList.isEmpty) swapsList = <ProductSwap>[];
      menuData = null;
    }

    // --- STEP 2: LEGACY FALLBACK FOR HISTORICAL MESSAGES ---
    if (intent == null && scanData == null && mealLog == null && symptomLogs.isEmpty && swapsList.isEmpty) {
      final legacyTags = ['INTENT', 'SYMPTOM', 'SYMPTOM_CONTEXT', 'MEAL', 'SCAN', 'SWAPS', 'SCAN_CONTEXT', 'SWAPS_CONTEXT', 'SWAP_CONTEXT'];
      for (final tag in legacyTags) {
        if ((tag == 'SWAPS_CONTEXT' || tag == 'SWAP_CONTEXT') && !isExplicitSwapRequest && swapsList.isEmpty) continue;
        final lStart = '[${tag.toLowerCase()}]';
        final lEnd = '[/${tag.toLowerCase()}]';
        final lIndex = lowerText.indexOf(lStart);
        if (lIndex != -1) {
          final lEndIndex = lowerText.indexOf(lEnd, lIndex + lStart.length);
          final lContent = lEndIndex != -1 ? text.substring(lIndex + lStart.length, lEndIndex) : text.substring(lIndex + lStart.length);
          try {
            var jsonStr = ModelUtils.extractJson(lContent, isArray: tag == 'SWAPS');
            if (jsonStr == null && (tag == 'SWAPS_CONTEXT' || tag == 'SWAP_CONTEXT')) {
              jsonStr = ModelUtils.extractJson(_unescapeJsonQuotes(lContent));
            }
            if (jsonStr != null) {
              final decoded = jsonDecode(jsonStr);
              if (tag == 'INTENT' && decoded is Map) {
                intent = decoded['category']?.toString();
                if (decoded['confidence'] != null) {
                  metadata['intentConfidence'] = (decoded['confidence'] as num).toDouble();
                }
              } else if ((tag == 'SCAN' || tag == 'SCAN_CONTEXT') && decoded is Map) {
                final scanMap = Map<String, dynamic>.from(decoded);
                _markUnsupportedModelZero(scanMap, source: source);
                scanData = ScanResult.fromMap(scanMap).copyWith(
                  source: source,
                  userImageUrl: imageUrl,
                  chatMessageId: chatMessageId,
                  scanId: chatMessageId != null ? '${chatMessageId}_scan' : null,
                  rawData: scanMap,
                  promptVersion: promptVersion,
                );
              } else if (tag == 'MEAL' && decoded is Map) {
                mealLog = MealLog.fromMap(Map<String, dynamic>.from(decoded)).copyWith(source: source ?? 'chat', promptVersion: promptVersion);
              } else if ((tag == 'SYMPTOM' || tag == 'SYMPTOM_CONTEXT') && decoded is Map) {
                final rawItems = decoded['items'] ?? decoded['symptoms'] ?? [decoded];
                if (rawItems is List) {
                  for (final item in rawItems) {
                    if (item is Map) {
                      symptomLogs.add(SymptomLog.fromMap(Map<String, dynamic>.from(item)).copyWith(source: source ?? 'chat', provenance: RecordProvenance.aiExtracted, promptVersion: promptVersion));
                    }
                  }
                } else if (rawItems is Map) {
                  symptomLogs.add(SymptomLog.fromMap(Map<String, dynamic>.from(rawItems)).copyWith(source: source ?? 'chat', provenance: RecordProvenance.aiExtracted, promptVersion: promptVersion));
                }
              } else if (tag == 'SWAPS') {
                swapsList = ModelUtils.parseModelList<ProductSwap>(decoded, ProductSwap.fromMap);
              } else if ((tag == 'SWAPS_CONTEXT' || tag == 'SWAP_CONTEXT') && decoded is Map && decoded['items'] is List) {
                swapsList = ModelUtils.parseModelList<ProductSwap>(decoded['items'], ProductSwap.fromMap);
              }
            }
          } catch (_) {}
        }
      }
    }

    // Reconcile the AI's structured extraction against explicit symptom
    // reports in the user's own message, ensuring all explicitly reported
    // known symptoms are logged even if omitted by the AI model.
    if (userText != null && userText.isNotEmpty) {
      final explicitSymptomReports = ExplicitSymptomReportDetector.extract(userText);
      for (final report in explicitSymptomReports) {
        final extractedIndex = symptomLogs.indexWhere((symptom) {
          final family = ExplicitSymptomReportDetector.familyForName(symptom.symptom);
          return family == report.family;
        });
        if (extractedIndex >= 0) {
          symptomLogs[extractedIndex] = symptomLogs[extractedIndex].copyWith(
            sleep: symptomLogs[extractedIndex].sleep ?? report.sleep,
            originalMessage: userText.trim().isNotEmpty ? userText.trim() : symptomLogs[extractedIndex].originalMessage,
          );
        } else if (hasSymptomTag) {
          symptomLogs.add(
            SymptomLog(
              symptom: report.symptom,
              chatMessageId: chatMessageId,
              createdAt: DateTime.now(),
              source: source ?? 'chat',
              provenance: RecordProvenance.explicitChatReport,
              promptVersion: promptVersion,
              sleep: report.sleep,
              originalMessage: userText.trim(),
            ),
          );
        }
      }
    }

    // Keep the exact user message with each extracted record, and collapse
    // duplicate names/families before deterministic document IDs are assigned.
    final originalMessage = userText;
    final seenSymptoms = <String>{};
    final uniqueSymptoms = <SymptomLog>[];
    for (final symptom in symptomLogs) {
      if (!ExplicitSymptomReportDetector.isKnownSymptom(symptom.symptom)) {
        continue;
      }
      final canonicalName = ExplicitSymptomReportDetector.canonicalName(symptom.symptom) ?? symptom.symptom;
      final normalizedName = canonicalName.toLowerCase().replaceAll(RegExp('[^a-z0-9]+'), ' ').trim();
      final family = ExplicitSymptomReportDetector.familyForName(canonicalName);
      final dedupeKey = family == null ? normalizedName : 'family:$family';
      if (normalizedName.isEmpty || normalizedName == 'unknown' || normalizedName == 'string' || !seenSymptoms.add(dedupeKey)) {
        continue;
      }
      uniqueSymptoms.add(symptom.copyWith(symptom: canonicalName, originalMessage: originalMessage?.trim().isNotEmpty == true ? originalMessage : symptom.originalMessage));
    }
    symptomLogs
      ..clear()
      ..addAll(uniqueSymptoms);

    // --- STEP 2.6: ENRICH SYMPTOMS WITH FOOD NAME AND IMAGE URL ---
    final resolvedFoodName = scanData?.productName ?? (mealLog != null && mealLog.items.isNotEmpty ? mealLog.items.join(', ') : null);
    final resolvedImageUrl = imageUrl ?? scanData?.userImageUrl ?? scanData?.imageUrl;

    if (symptomLogs.isNotEmpty && (resolvedFoodName != null || resolvedImageUrl != null)) {
      final enrichedSymptoms = symptomLogs.map((s) => s.copyWith(foodName: s.foodName ?? resolvedFoodName, imageUrl: s.imageUrl ?? resolvedImageUrl)).toList();
      symptomLogs
        ..clear()
        ..addAll(enrichedSymptoms);
    }

    // --- STEP 3: UI STRIPPING ---
    displayOutput = stripAiStructuredDataForDisplay(text);
    displayOutput = _stripHallucinatedSensitivityConflicts(displayOutput, userSensitivities);
    displayOutput = _removeSensitivePraiseFromWorkingWell(displayOutput, userSensitivities);
    displayOutput = _sanitizeSensitiveRecommendationProse(displayOutput, userSensitivities);
    displayOutput = _appendLinkedSymptomNote(displayOutput, resolvedFoodName, insight, patterns);

    if (isLabelOrMenuScan) {
      swapsList = const [];
      mealLog = null;
    } else if (swapsList.isEmpty && displayOutput.trim().isNotEmpty) {
      // 🚀 Fallback: Extract swaps from Markdown prose narrative when JSON [swaps] was omitted or empty
      swapsList = _parseSwapsFromMarkdownProse(displayOutput, fallbackSwaps: fallbackSwaps, userSensitivities: userSensitivities);
      if (swapsList.isNotEmpty) {
        AppLogger.ai('ProcessChatTagUseCase: recovered ${swapsList.length} swap card(s) from Markdown prose narrative');
      }
    }

    final normalizedSwapSourceFoodName = sourceFoodName?.trim().isNotEmpty == true
        ? sourceFoodName!.trim()
        : (scanData?.productName.trim().isNotEmpty == true
              ? scanData!.productName.trim()
              : (mealLog?.items.isNotEmpty == true ? mealLog!.items.join(', ') : _inferSwapSourceFromNarrative(displayOutput)));

    if (normalizedSwapSourceFoodName?.isNotEmpty == true && (intent?.toUpperCase().contains('SWAP') == true || swapsList.isNotEmpty)) {
      metadata['swapSourceFoodName'] = normalizedSwapSourceFoodName;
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
      scanData = scanData.copyWith(
        swaps: isLabelOrMenuScan ? const [] : swapsList,
        score: isLabelOrMenuScan ? null : scanData.score,
        scoreAvailable: isLabelOrMenuScan ? false : scanData.scoreAvailable,
        consumed: isLabelOrMenuScan ? null : scanData.consumed,
      );
    }

    final confidence = (metadata['confidence'] as num?)?.toDouble();

    // J-4 §17: stamp every extracted record with the serving prompt/model.
    // Versions ride the sub-objects (the persisted artifacts); the carrier
    // result stays lean.
    if (promptVersion != null || servedModel != null) {
      scanData = scanData?.copyWith(promptVersion: promptVersion, model: servedModel);
      mealLog = mealLog?.copyWith(promptVersion: promptVersion, model: servedModel);
      for (var i = 0; i < symptomLogs.length; i++) {
        // Only symptoms parsed from the AI block should carry the serving
        // prompt/model metadata. Explicit user reports use user provenance.
        if (symptomLogs[i].provenance != RecordProvenance.aiExtracted) {
          continue;
        }
        symptomLogs[i] = symptomLogs[i].copyWith(promptVersion: promptVersion, model: servedModel);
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
      metadata: AiAnalysisMetadata.fromMap(metadata),
      confidence: confidence,
      schemaVersion: schemaVersion,
      verdict: verdict,
    );
  }

  List<ProductSwap> _parseSwapsFromMarkdownProse(String narrative, {List<ProductSwap> fallbackSwaps = const [], List<String> userSensitivities = const []}) {
    final swaps = <ProductSwap>[];
    if (narrative.trim().isEmpty) return swaps;

    // Search for explicit swap section headers
    final swapSectionRegex = RegExp(
      r'(?:\*\*)?(?:Would\s+I\s+swap\s+anything\??|Recommended\s+Swaps|Food\s+Swaps|Better\s+Alternatives|Healthy\s+Swaps|Try\s+these\s+instead)(?:\*\*)?[:\n\r]+([\s\S]*?)(?=(?:\n\n#|\n\n\*\*The\s+GutGood\s+take|\n\n\[GUTGOOD_DATA\]|$))',
      caseSensitive: false,
    );

    final match = swapSectionRegex.firstMatch(narrative);
    // Only parse swaps if a dedicated swap section header was actually found
    if (match == null) return swaps;
    final targetText = match.group(1)!;

    // Reserved non-food section titles that must never be parsed as swap food items
    final reservedSectionTitles = {
      'the gutgood take',
      'gutgood take',
      'what\'s working',
      'whats working',
      'one thing to consider',
      'would i swap anything',
      'recommended swaps',
      'gutgood rating',
      'key considerations',
      'reasoning',
      'summary',
      'honestly',
    };

    // Match bullet points, numbered lines, or emoji-prefixed lines with bold titles
    final lineRegex = RegExp(r'(?:^|\n)\s*(?:(?:[\*\-\•]|\d+\.)\s*)?(?:\S+\s+)?\*\*([^\*]+)\*\*\s*(?:[:\-\—–]\s*)?([^\n\r]*)');

    for (final m in lineRegex.allMatches(targetText)) {
      final rawTitle = m.group(1)?.trim();
      final description = m.group(2)?.trim();

      if (rawTitle == null || rawTitle.isEmpty || rawTitle.length < 2) continue;
      final lowerTitle = rawTitle.toLowerCase().replaceAll(RegExp(r'[^a-z0-9\s]'), '').trim();

      if (reservedSectionTitles.any(lowerTitle.contains)) {
        continue;
      }

      final subtitle = (description != null && description.trim().isNotEmpty) ? description.trim() : 'Healthy gut-friendly alternative.';

      final cleanTitle = rawTitle.replaceFirst(RegExp(r'^[^\w\s]+\s*'), '').trim();

      final title = cleanTitle.isNotEmpty ? cleanTitle : rawTitle;
      final candidate = ProductSwap(title: title, subtitle: subtitle, imageKeyword: title.toLowerCase(), tag: 'ALTERNATIVE');

      if (userSensitivities.isNotEmpty && swapConflictsWithSensitivities(candidate, userSensitivities)) {
        continue;
      }

      swaps.add(candidate);
    }

    return normalizeSwapCards(swaps, fallbackSwaps);
  }
}

Map<String, String> _inferNutrientLevelsFromScanMap(Map<String, dynamic> scanMap) {
  final ingredients = scanMap['ingredients'] is List ? (scanMap['ingredients'] as List) : const <dynamic>[];
  final textEvidence = [
    scanMap['productName']?.toString() ?? '',
    scanMap['foodType']?.toString() ?? '',
    ...ingredients.map((i) => i is Map ? '${i['name'] ?? ''} ${i['impact'] ?? ''}' : ''),
  ].join(' ');

  final inferred = NutrientInferenceUtils.inferFromText(textEvidence: textEvidence);
  return {'sugars': inferred.sugars, 'salt': inferred.salt, 'fat': inferred.fat, 'saturated-fat': inferred.saturatedFat};
}
