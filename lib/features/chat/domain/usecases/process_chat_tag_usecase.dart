import 'dart:convert';

import 'package:gutgood/core/ai/classification/explicit_symptom_report_detector.dart';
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
  'pancake': RegExp(r'\b(pancakes?|hotcakes?|flapjacks?|waffles?|crepes?)\b'),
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

ProductSwap? _swapFromExplicitRecommendation(String narrative, {required String sourceFoodName}) {
  final heading = RegExp(
    r'^\s*(?:#{1,6}\s*)?(?:\*\*|__)?\s*'
    r'(?:would i swap anything\??|recommended swaps?|suggested swaps?)'
    r'\s*(?:\*\*|__)?\s*:?\s*$',
    caseSensitive: false,
    multiLine: true,
  ).firstMatch(narrative);
  if (heading == null) return null;

  var section = narrative.substring(heading.end);
  final nextHeading = RegExp(r'^\s*(?:#{1,6}\s+|\*\*[^*\n]+\*\*\s*$)', multiLine: true).firstMatch(section);
  if (nextHeading != null) {
    section = section.substring(0, nextHeading.start);
  }

  final boldRecommendation = RegExp(r'\*\*([^*\n]{2,80})\*\*\s*(?::|[—–-])\s*(.+)');
  final plainRecommendation = RegExp(r'^\s*(?:[-*•]\s*)?(.{2,80}?)\s*:\s*(.+)$');
  for (final line in section.split('\n')) {
    final trimmed = line.trim();
    if (trimmed.isEmpty) continue;
    final match = boldRecommendation.firstMatch(trimmed) ?? plainRecommendation.firstMatch(trimmed);
    if (match == null) continue;

    var title = match.group(1)!.trim().replaceAll(RegExp('[*_`]'), '');
    // Some responses place a food emoji before an unformatted title. Remove
    // only a leading emoji token; preserve non-English food names verbatim.
    final firstSpace = title.indexOf(' ');
    if (firstSpace > 0) {
      final firstToken = title.substring(0, firstSpace);
      final startsWithEmoji = firstToken.runes.any((rune) => rune >= 0x1f000 || (rune >= 0x2600 && rune <= 0x27bf));
      if (startsWithEmoji) title = title.substring(firstSpace + 1).trimLeft();
    }
    final reason = match.group(2)!.trim();
    final normalizedTitle = title.toLowerCase();
    if (title.isEmpty || reason.isEmpty || normalizedTitle.contains('no swap') || normalizedTitle.contains('keep the meal')) {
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

final _sensitivityFoodMatchers = <String, RegExp>{
  'dairy': RegExp(r'\b(dairy|milk|cheese|yogurt|yoghurt|butter|cream|whey|casein|ghee|custard)\b'),
  'eggs': RegExp(r'\b(egg|eggs|french toast|pancakes?|waffles?|crepes?|mayonnaise|mayo|meringue)\b'),
  // Match explicit gluten sources, not generic dishes or a safe claim such as
  // "gluten-free pancakes". A dish name alone does not establish its ingredients.
  'gluten': RegExp(
    r'\b(?:wheat(?:\s+flour)?|barley|rye|seitan|semolina|spelt|farro|bulgur|couscous|'
    r'malted?\s+barley|malt extract|contains? gluten|gluten[- ]containing)\b',
  ),
  'peanuts': RegExp(r'\b(peanut|peanuts|groundnut|groundnuts)\b'),
  'tree nuts': RegExp(r'\b(tree nuts?|almond|walnut|cashew|pistachio|hazelnut|pecan|macadamia)\b'),
  'seed oils': RegExp(r'\b(seed oils?|canola oil|sunflower oil|sesame oil|soybean oil|vegetable oil)\b'),
  'sesame': RegExp(r'\b(sesame|tahini)\b'),
  'shellfish': RegExp(r'\b(shellfish|shrimp|prawn|crab|lobster|mussel|oyster|scallop)\b'),
  'fish': RegExp(r'\b(fish|salmon|tuna|cod|anchovy|sardine|trout|mackerel)\b'),
  'soy': RegExp(r'\b(soy|soya|tofu|edamame|tempeh)\b'),
  'spicy foods': RegExp(r'\b(chili|chilli|chile|hot sauce|cayenne|jalapeño|jalapeno)\b'),
  'sugar': RegExp(r'\b(added sugar|sugary|sweetened|syrup|candy|chocolate cake|fruit tart|tart|cake|pastry|dessert)\b'),
  'artificial dyes': RegExp(r'\b(artificial dyes?|food dyes?|artificial colours?|artificial colors?)\b'),
  'fast food': RegExp(r'\b(fast food|drive[- ]through)\b'),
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

List<String> _sourceMealComponents(Map<String, dynamic> scan) {
  final components = <String>{};
  void addNames(Object? raw) {
    if (raw is! List) return;
    for (final value in raw) {
      final name = value is Map ? value['name']?.toString().trim() : value?.toString().trim();
      if (name != null && name.isNotEmpty && name.toLowerCase() != 'string') {
        components.add(name);
      }
    }
  }

  addNames(scan['ingredients']);
  final meal = ModelUtils.parseMap(scan['meal']);
  addNames(meal['items']);
  final normalizedProduct = scan['productName']?.toString().trim().toLowerCase();
  components.removeWhere((name) => name.toLowerCase() == normalizedProduct);
  return components.toList(growable: false);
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
    r'\b(?:taco|tacos|beef|chicken|fish|salad|soup|egg|eggs|protein|fiber|carbs|carbohydrates|iron|magnesium|potassium|calcium|vitamin|vitamins|fat|fats|nutrients?|ingredients?|meal|dish|food)\b',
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

bool _swapConflictsWithSensitivities(ProductSwap swap, List<String> sensitivities) {
  // Filter against the alternative's identity and its benefit tags. The
  // subtitle/whyBetterOption often names the source food ("instead of shrimp")
  // or explains that the swap avoids an allergen; those mentions are not
  // ingredients in the recommended alternative.
  final targetFood = <String>[swap.title, swap.badge ?? '', ...swap.benefits].join(' ').toLowerCase();
  return _matchingSensitivity(targetFood, sensitivities) != null;
}

String _appendSensitivityNote(String output, String note) {
  final heading = RegExp(r'^\s*(?:#{1,6}\s*)?(?:\*\*|__)?\s*one thing to consider\s*(?:\*\*|__)?\s*:?[ \t]*$', caseSensitive: false, multiLine: true).firstMatch(output);
  if (heading == null) {
    final nextHeading = RegExp(r'^\s*(?:#{1,6}\s+|\*\*[^*\n]+\*\*\s*$)', multiLine: true).firstMatch(output);
    if (nextHeading == null) return '$output\n\n**One thing to consider**\n\n$note';
    return '${output.substring(0, nextHeading.start)}**One thing to consider**\n\n$note\n\n${output.substring(nextHeading.start)}';
  }

  final content = output.substring(heading.end);
  final nextHeading = RegExp(r'^\s*(?:#{1,6}\s+|\*\*[^*\n]+\*\*\s*$)', multiLine: true).firstMatch(content);
  final end = nextHeading?.start ?? content.length;
  final current = content.substring(0, end).trim();
  final rest = nextHeading == null ? '' : content.substring(nextHeading.start);
  return '${output.substring(0, heading.end)}\n\n${current.isEmpty ? note : '$current\n\n$note'}${rest.isEmpty ? '' : '\n\n$rest'}';
}

String _removeSensitivePraiseFromWorkingWell(String output, List<String> sensitivities) {
  final heading = RegExp(r"""^\s*(?:#{1,6}\s*)?(?:\*\*|__)?\s*what[’']s working\s*(?:\*\*|__)?\s*:?[ \t]*$""", caseSensitive: false, multiLine: true).firstMatch(output);
  if (heading == null) return output;

  final section = output.substring(heading.end);
  final nextHeading = RegExp(r'^\s*(?:#{1,6}\s+|\*\*[^*\n]+\*\*\s*$)', multiLine: true).firstMatch(section);
  final end = nextHeading?.start ?? section.length;
  final body = section.substring(0, end);
  final paragraphs = body.split(RegExp(r'\n\s*\n'));
  final kept = <String>[];
  final notes = <String>[];

  for (final paragraph in paragraphs) {
    final item = RegExp(r'\*\*([^*\n]+)\*\*\s*:').firstMatch(paragraph);
    final title = item?.group(1)?.trim();
    final sensitivity = title == null ? null : _matchingSensitivity(title, sensitivities);
    if (sensitivity == null) {
      kept.add(paragraph);
      continue;
    }
    notes.add('The $title appears to match your selected $sensitivity sensitivity. Check its ingredients if you want to avoid it.');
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
  final nextHeading = RegExp(r'^\s*(?:#{1,6}\s+|\*\*[^*\n]+\*\*\s*$)', multiLine: true).firstMatch(section);
  final end = nextHeading?.start ?? section.length;
  final body = section.substring(0, end);
  final matched = _matchingSensitivities(body, sensitivities);
  if (matched.isEmpty) return output;

  final sensitivityLabel = matched.length == 1 ? '${matched.single.toLowerCase()} sensitivity' : '${matched.map((value) => value.toLowerCase()).join(' and ')} sensitivities';
  final replacement = 'That suggestion includes foods matching your selected $sensitivityLabel. Choose an option that avoids those ingredients.';
  final remainder = nextHeading == null ? '' : section.substring(nextHeading.start);
  return '${output.substring(0, heading.end)}\n\n$replacement${remainder.isEmpty ? '' : '\n\n$remainder'}';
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

String _replaceSwapNarrative(String output, ProductSwap? safeSwap) {
  final heading = RegExp(
    r'^\s*(?:#{1,6}\s*)?(?:\*\*|__)?\s*(?:would i swap anything\??|recommended swaps?|suggested swaps?)\s*(?:\*\*|__)?\s*:?[ \t]*$',
    caseSensitive: false,
    multiLine: true,
  ).firstMatch(output);
  if (heading == null) return output;

  final section = output.substring(heading.end);
  final nextHeading = RegExp(r'^\s*(?:#{1,6}\s+|\*\*[^*\n]+\*\*\s*$)', multiLine: true).firstMatch(section);

  final replacement = safeSwap == null
      ? 'I don’t have a clearly suitable alternative for your selected preferences.'
      : '🍽️ **${safeSwap.title}**: ${safeSwap.whyBetterOption.trim().isNotEmpty ? safeSwap.whyBetterOption.trim() : safeSwap.subtitle.trim()}';
  final remainingSections = nextHeading == null ? '' : '\n\n${section.substring(nextHeading.start)}';
  final headingText = output.substring(heading.start, heading.end).trim();
  return '${output.substring(0, heading.start)}$headingText\n\n$replacement$remainingSections';
}

void _normalizeCycleInsight(Map<String, dynamic> scanMap, String? selectedPhase) {
  final activePhase = _selectedCyclePhase(selectedPhase);
  final existing = scanMap['cycleInsight'] is Map ? Map<String, dynamic>.from(scanMap['cycleInsight'] as Map) : <String, dynamic>{};

  String? clean(Object? value) {
    final text = value?.toString().trim();
    if (text == null || text.isEmpty || {'string', 'null', 'unknown'}.contains(text.toLowerCase())) return null;
    return text;
  }

  final rawTags = existing['tags'];
  final tags = rawTags is List ? rawTags.where((tag) => tag is Map && tag.values.every((value) => value?.toString().toLowerCase() != 'string')).toList() : <dynamic>[];

  if (activePhase != null) {
    final responsePhase = clean(existing['phase']);
    final matchesSelectedPhase = responsePhase != null && _cyclePhaseKey(responsePhase) == _cyclePhaseKey(activePhase);
    final responseDescription = clean(existing['description']);
    final hasSpecificDescription = matchesSelectedPhase && responseDescription != null && !_isGenericCycleInsight(responseDescription);
    final foodName = clean(scanMap['productName']);
    final description = hasSpecificDescription
        ? responseDescription
        : foodName != null
        ? 'For $foodName, the available details do not support a specific connection to the $activePhase.'
        : 'The available food details do not support a specific connection to the $activePhase.';
    scanMap['cycleInsight'] = {'phase': activePhase, 'description': description, 'tags': hasSpecificDescription ? tags : <dynamic>[]};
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
List<ProductSwap> normalizeSwapCards(List<ProductSwap> swaps, List<ProductSwap> fallback, {String? sourceFoodName, List<String> sourceComponents = const [], bool requireCompleteMealSwap = false}) {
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
    final replacementFamily = familyFor(replaces ?? '');
    final mismatchedReplacement = sourceName.isNotEmpty && sourceFamily != null && replacementFamily != null && sourceFamily != replacementFamily;
    if (!isPlatter) {
      final family = sourceFamily == null ? null : _swapSourceFamilies[sourceFamily];
      if (family != null && !family.hasMatch(name)) continue;
      if (source.contains('pizza') && name.endsWith('crust')) continue;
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
    final cardBenefitTags = details.benefitTags
        .map((tag) => tag.trim())
        .where((tag) => tag.isNotEmpty && tag.toLowerCase() != 'string' && (product != null || !unsupportedClaim.hasMatch(tag)))
        .toSet()
        .take(3)
        .toList();
    final safeReason = hasUnsupportedComparison || mismatchedReplacement
        ? 'A ${details.category.trim().isEmpty ? 'food' : details.category.trim()} option to try instead of ${sourceName.isNotEmpty ? sourceName : 'the original meal'}.'
        : swap.subtitle;
    // Strip any legacy/detail-only fields from model output before it reaches
    // chat, scan history, or the swap recommendation cache. Those fields are
    // generated only by GenerateSwapDetailUseCase when a detail screen opens.
    swap = ProductSwap.fromMap({
      ...details.toCardMap(),
      'foodId': product?.barcode ?? product?.title ?? swap.title,
      'name': product?.title ?? swap.title,
      'title': product?.title ?? swap.title,
      'replaces': sourceName.isNotEmpty ? sourceName : details.replaces,
      'reason': safeReason,
      'subtitle': safeReason,
      // Keep the AI's card-specific comparison so Swap It can show the
      // intended source-vs-swap description instead of the generic fallback.
      'whyBetterOption': details.whyBetterOption?.trim().isNotEmpty == true ? details.whyBetterOption!.trim() : safeReason,
      'tag': 'TRY THIS',
      'impactLevel': product == null ? 'unknown' : details.impactLevel,
      'barcode': product?.barcode,
      'nutriscore': product?.nutriscore,
      'imageUrl': product?.imageUrl,
      'benefitTags': cardBenefitTags,
    });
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
    if (ModelUtils.tryParseScore(scanMap['score']) == 0 && (category == 'food' || category == 'meal' || category == 'product' || isBarcode)) {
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
    var sourceMealComponents = <String>[];
    var requireCompleteMealSwap = false;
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
    } else if (!RegExp(r'\[(INTENT|SYMPTOM|MEAL|SCAN|SWAPS|SCAN_CONTEXT|SWAPS_CONTEXT)\]', caseSensitive: false).hasMatch(text)) {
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
        // UNKNOWN is a fallback value, not a trustworthy UI mode. Gallery
        // uploads arrive through this path; keep the model's visually
        // detected label/menu mode instead of overwriting it with UNKNOWN.
        if (trustedMode != ImageMode.unknown && ImageMode.all.contains(trustedMode)) {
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
          for (final key in ['allergens', 'additives', 'servingsPerPack', 'portionEaten', 'nutriscore', 'barcode']) {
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
          scanMap['nutrientLevels'] = cleanLevels.isEmpty ? null : cleanLevels;
          const confidenceFields = {'identification', 'components', 'portion', 'nutrition'};
          scanMap['confidenceByField'] = {
            for (final field in confidenceFields)
              if (fieldConfidence.containsKey(field)) field: _validFieldConfidence(fieldConfidence[field]),
          };
        }
        _normalizeCycleInsight(scanMap, cyclePhase);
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
        sourceMealComponents = _sourceMealComponents(scanMap);
        requireCompleteMealSwap = isFoodPhoto && sourceMealComponents.length >= 2;
        _markUnsupportedModelZero(scanMap, source: source);
        // 🚀 Professional ID Mapping: Ensure the scanId used in Firestore (convention: msgId_scan)
        // is attached to the model so hydration works correctly when viewing full reports.
        // We also pass 'decoded' as rawData so all context (meal strategy, etc.) is preserved.
        final rawData = Map<String, dynamic>.from(decoded)..['scan'] = scanMap;
        scanData = ScanResult.fromMap(
          scanMap,
        ).copyWith(source: imageMode ?? source, userImageUrl: imageUrl, chatMessageId: chatMessageId, scanId: chatMessageId != null ? '${chatMessageId}_scan' : null, rawData: rawData);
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

      if (decoded['meal'] != null && decoded['meal'] is Map<String, dynamic> && !isLabelOrMenuScan) {
        if (scanData == null) {
          mealLog = MealLog.fromMap({...decoded['meal'], 'photoUrl': imageUrl, 'chatMessageId': chatMessageId}).copyWith(source: source ?? 'chat');
        }
      }

      if (decoded['symptoms'] != null) {
        final rawSymptoms = decoded['symptoms'];
        if (rawSymptoms is List) {
          for (final s in rawSymptoms) {
            if (s is Map) {
              final map = Map<String, dynamic>.from(s);
              symptomLogs.add(SymptomLog.fromMap({...map, 'chatMessageId': chatMessageId}).copyWith(source: source ?? 'chat', provenance: RecordProvenance.aiExtracted));
            } else if (s != null && s.toString().trim().isNotEmpty) {
              symptomLogs.add(SymptomLog(symptom: s.toString().trim(), chatMessageId: chatMessageId, createdAt: DateTime.now(), source: source ?? 'chat', provenance: RecordProvenance.aiExtracted));
            }
          }
        } else if (rawSymptoms is Map) {
          final map = Map<String, dynamic>.from(rawSymptoms);
          symptomLogs.add(SymptomLog.fromMap({...map, 'chatMessageId': chatMessageId}).copyWith(source: source ?? 'chat', provenance: RecordProvenance.aiExtracted));
        } else if (rawSymptoms is String && rawSymptoms.trim().isNotEmpty) {
          symptomLogs.add(SymptomLog(symptom: rawSymptoms.trim(), chatMessageId: chatMessageId, createdAt: DateTime.now(), source: source ?? 'chat', provenance: RecordProvenance.aiExtracted));
        }
      }

      if (decoded['swaps'] != null && decoded['swaps'] is List) {
        swapsList = ModelUtils.parseModelList<ProductSwap>(decoded['swaps'], ProductSwap.fromMap);
      }

      if (decoded['metadata'] != null && decoded['metadata'] is Map<String, dynamic>) {
        metadata.addAll(decoded['metadata']);
      }
    }

    // Conversational turns may still contain an explicitly reported symptom,
    // which is extracted above, but must not create food, meal, swap, or menu
    // records from model-invented tags such as [SCAN_CONTEXT].
    // The active request intent is authoritative for this boundary.
    final expectedNoFoodRecordIntent = expectedIntent?.trim().toUpperCase();
    if (expectedNoFoodRecordIntent == UserIntent.generalChat ||
        expectedNoFoodRecordIntent == UserIntent.weightSupport) {
      intent = expectedNoFoodRecordIntent;
      imageMode = null;
      scanData = null;
      mealLog = null;
      swapsList = <ProductSwap>[];
      menuData = null;
    }

    // --- STEP 2: LEGACY FALLBACK FOR HISTORICAL MESSAGES ---
    if (expectedNoFoodRecordIntent != UserIntent.generalChat &&
        expectedNoFoodRecordIntent != UserIntent.weightSupport &&
        intent == null &&
        scanData == null &&
        mealLog == null &&
        symptomLogs.isEmpty &&
        swapsList.isEmpty) {
      final legacyTags = ['INTENT', 'SYMPTOM', 'MEAL', 'SCAN', 'SWAPS', 'SCAN_CONTEXT', 'SWAPS_CONTEXT'];
      final isExplicitSwapRequest = RegExp(r'\b(swap|swaps|alternative|alternatives)\b', caseSensitive: false).hasMatch(userText ?? '');
      for (final tag in legacyTags) {
        if (tag == 'SWAPS_CONTEXT' && !isExplicitSwapRequest) continue;
        final lStart = '[${tag.toLowerCase()}]';
        final lEnd = '[/${tag.toLowerCase()}]';
        final lIndex = lowerText.indexOf(lStart);
        if (lIndex != -1) {
          final lEndIndex = lowerText.indexOf(lEnd, lIndex + lStart.length);
          final lContent = lEndIndex != -1 ? text.substring(lIndex + lStart.length, lEndIndex) : text.substring(lIndex + lStart.length);
          try {
            var jsonStr = ModelUtils.extractJson(lContent, isArray: tag == 'SWAPS');
            if (jsonStr == null && tag == 'SWAPS_CONTEXT') {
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
                scanData = ScanResult.fromMap(
                  scanMap,
                ).copyWith(source: source, userImageUrl: imageUrl, chatMessageId: chatMessageId, scanId: chatMessageId != null ? '${chatMessageId}_scan' : null, rawData: scanMap);
              } else if (tag == 'MEAL' && decoded is Map) {
                mealLog = MealLog.fromMap(Map<String, dynamic>.from(decoded)).copyWith(source: source ?? 'chat');
              } else if (tag == 'SYMPTOM' && decoded is Map) {
                symptomLogs.add(SymptomLog.fromMap(Map<String, dynamic>.from(decoded)).copyWith(source: source ?? 'chat', provenance: RecordProvenance.aiExtracted));
              } else if (tag == 'SWAPS') {
                swapsList = ModelUtils.parseModelList<ProductSwap>(decoded, ProductSwap.fromMap);
              } else if (tag == 'SWAPS_CONTEXT' && decoded is Map && decoded['items'] is List) {
                swapsList = ModelUtils.parseModelList<ProductSwap>(decoded['items'], ProductSwap.fromMap);
              }
            }
          } catch (_) {}
        }
      }
    }

    // Reconcile the AI's structured extraction against explicit symptom
    // reports in the user's own message. The deterministic detector is a
    // safety net for a missing/omitted AI `symptoms` array; it never reads the
    // assistant narrative, so assistant wording cannot create a user report.
    final explicitSymptomReports = ExplicitSymptomReportDetector.extract(userText ?? '');
    for (final report in explicitSymptomReports) {
      final alreadyExtracted = symptomLogs.any((symptom) {
        final family = ExplicitSymptomReportDetector.familyForName(symptom.symptom);
        return family == report.family;
      });
      if (alreadyExtracted) continue;
      symptomLogs.add(
        SymptomLog(symptom: report.symptom, sleep: report.sleep, chatMessageId: chatMessageId, createdAt: DateTime.now(), source: source ?? 'chat', provenance: RecordProvenance.explicitChatReport),
      );
    }

    // Keep the exact user message with each extracted record, and collapse
    // duplicate names/families before deterministic document IDs are assigned.
    final originalMessage = userText;
    final seenSymptoms = <String>{};
    final uniqueSymptoms = <SymptomLog>[];
    for (final symptom in symptomLogs) {
      final normalizedName = symptom.symptom.toLowerCase().replaceAll(RegExp('[^a-z0-9]+'), ' ').trim();
      final family = ExplicitSymptomReportDetector.familyForName(symptom.symptom);
      final dedupeKey = family == null ? normalizedName : 'family:$family';
      if (normalizedName.isEmpty || normalizedName == 'unknown' || normalizedName == 'string' || !seenSymptoms.add(dedupeKey)) {
        continue;
      }
      uniqueSymptoms.add(symptom.copyWith(originalMessage: originalMessage?.trim().isNotEmpty == true ? originalMessage : symptom.originalMessage));
    }
    symptomLogs
      ..clear()
      ..addAll(uniqueSymptoms);

    // A clear first-person report is sufficient to persist the user's
    // symptom even if the model incorrectly declines persistence. The
    // persister still keeps AI confidence gates for any scan/meal facts.
    if (explicitSymptomReports.isNotEmpty) {
      metadata['requiresPersistence'] = true;
    }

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
    displayOutput = _removeSensitivePraiseFromWorkingWell(displayOutput, userSensitivities);
    displayOutput = _sanitizeSensitiveRecommendationProse(displayOutput, userSensitivities);

    final normalizedSwapSourceFoodName = sourceFoodName?.trim().isNotEmpty == true
        ? sourceFoodName!.trim()
        : (scanData?.productName.trim().isNotEmpty == true
              ? scanData!.productName.trim()
              : (mealLog?.items.isNotEmpty == true ? mealLog!.items.join(', ') : _inferSwapSourceFromNarrative(displayOutput)));
    if (swapsList.isEmpty && imageMode?.toUpperCase() == ImageMode.food && normalizedSwapSourceFoodName?.isNotEmpty == true) {
      final proseSwap = _swapFromExplicitRecommendation(displayOutput, sourceFoodName: normalizedSwapSourceFoodName!);
      if (proseSwap != null) swapsList = [proseSwap];
    }
    final swapsBeforeSensitivityFilter = swapsList.length;
    final safeModelSwaps = swapsList.where((swap) => !_swapConflictsWithSensitivities(swap, userSensitivities)).toList();
    final safeFallbackSwaps = fallbackSwaps.where((swap) => !_swapConflictsWithSensitivities(swap, userSensitivities)).toList();
    if (normalizedSwapSourceFoodName?.isNotEmpty == true && (intent?.toUpperCase().contains('SWAP') == true || swapsList.isNotEmpty)) {
      metadata['swapSourceFoodName'] = normalizedSwapSourceFoodName;
    }
    // Sensitivity filtering is a local safety pass, not a failed model response;
    // do not count these as discarded cards that would trigger another AI call.
    final returnedSwapCount = safeModelSwaps.length;
    final returnedSwapNames = safeModelSwaps.map((swap) => swap.title.trim()).where((name) => name.isNotEmpty).toList();
    swapsList = normalizeSwapCards(
      safeModelSwaps,
      safeFallbackSwaps,
      sourceFoodName: normalizedSwapSourceFoodName,
      sourceComponents: sourceMealComponents,
      requireCompleteMealSwap: requireCompleteMealSwap,
    );
    final acceptedNames = swapsList.map((swap) => swap.title.trim().toLowerCase()).toSet();
    final discardedNames = returnedSwapNames.where((name) => !acceptedNames.contains(name.toLowerCase())).toSet().toList();
    if (safeModelSwaps.length < swapsBeforeSensitivityFilter) {
      metadata['sensitivityFilteredSwapCount'] = swapsBeforeSensitivityFilter - safeModelSwaps.length;
    }
    if (safeModelSwaps.length < swapsBeforeSensitivityFilter || discardedNames.isNotEmpty) {
      displayOutput = _replaceSwapNarrative(displayOutput, swapsList.isEmpty ? null : swapsList.first);
    }
    if (returnedSwapCount > swapsList.length) {
      metadata['discardedSwapCount'] = returnedSwapCount - swapsList.length;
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
      metadata: metadata,
      confidence: confidence,
      schemaVersion: schemaVersion,
      verdict: verdict,
    );
  }
}
