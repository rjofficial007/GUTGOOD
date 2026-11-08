import 'package:gutgood/core/models/models.dart';

/// Negative associations from the user's logs that can justify a food swap.
/// These are observations, not claims that a food caused a symptom.
abstract final class NegativeFoodEvidence {
  static const _negativeImpactTypes = {'negative', 'trigger', 'watch', 'bad'};
  static const _positiveImpactTypes = {'positive', 'supportive', 'healing', 'good'};
  static const _negativeSignals = [
    'bloating',
    'headache',
    'pain',
    'gas',
    'nausea',
    'cramp',
    'fatigue',
    'sluggish',
    'low energy',
    'energy drop',
    'discomfort',
    'reflux',
    'heartburn',
    'indigestion',
    'poor sleep',
    'interrupted sleep',
    'restless sleep',
    'diarrhea',
    'constipation',
    'high sodium',
    'high saturated fat',
    'low fiber',
    'high added sugar',
  ];

  /// Maps normalized logged-food names to the evidence that made them
  /// relevant for a swap.
  static Map<String, NegativeFoodSignal> collect(
    AIInsight? insight, {
    Iterable<BodyPattern> additionalPatterns = const [],
  }) {
    final signals = <String, _SignalBuilder>{};

    _SignalBuilder signalFor(String sourceName) {
      final key = normalize(sourceName);
      return signals.putIfAbsent(key, () => _SignalBuilder(sourceName: sourceName.trim()));
    }

    for (final impact in insight?.foodImpacts ?? const <FoodImpact>[]) {
      if (!_isNegativeImpact(impact)) continue;
      final name = impact.food.trim();
      if (name.isEmpty) continue;
      final signal = signalFor(name);
      signal.impactCount++;
      signal
        ..addContext(impact.effect)
        ..imageUrl ??= impact.userImageUrl ?? impact.imageUrl;
    }

    final patterns = <BodyPattern>[];
    final seenPatterns = <String>{};
    for (final pattern in [
      if (insight != null) ...insight.detectedPatterns,
      ...additionalPatterns,
    ]) {
      final key = '${pattern.id ?? ''}:${pattern.type}:${pattern.trigger}:${pattern.reaction}';
      if (seenPatterns.add(key)) patterns.add(pattern);
    }

    for (final pattern in patterns) {
      // A timing pattern can be associated with a meal without identifying
      // the food itself as the negative factor. Don't turn that into a food
      // substitution recommendation.
      if (_isTimingOnlyPattern(pattern) || !_isNegativePattern(pattern)) {
        continue;
      }
      final mealCounts = <String, int>{};
      for (final occurrence in pattern.occurrences) {
        final mealName = occurrence.mealName.trim();
        if (mealName.isEmpty) continue;
        final key = normalize(mealName);
        mealCounts[key] = (mealCounts[key] ?? 0) + 1;
        final signal = signalFor(mealName);
        signal.patternCount = signal.patternCount < mealCounts[key]! ? mealCounts[key]! : signal.patternCount;
        signal
          ..addContext(occurrence.reaction)
          ..addContext(pattern.reaction)
          ..imageUrl ??= occurrence.imageUrl;
      }

      if (mealCounts.isNotEmpty) continue;

      // Older saved patterns may not contain occurrence rows. Their explicit
      // food list is still useful as evidence for a swap.
      final involvedFoods = pattern.involvedFoods.map((food) => food.trim()).where((food) => food.isNotEmpty).toList();
      final fallbackNames = involvedFoods.isNotEmpty ? involvedFoods : [pattern.trigger];
      for (final name in fallbackNames) {
        if (name.trim().isEmpty) continue;
        final signal = signalFor(name);
        signal.patternCount = signal.patternCount < pattern.frequency ? pattern.frequency : signal.patternCount;
        signal
          ..addContext(pattern.reaction)
          ..addContext(pattern.description);
      }
    }

    for (final food in insight?.triggerFoods ?? const <TriggerFood>[]) {
      final name = food.name.trim();
      if (name.isEmpty) continue;
      final signal = signalFor(name);
      signal.impactCount = signal.impactCount < 1 ? 1 : signal.impactCount;
      signal
        ..addContext(food.effect)
        ..imageUrl ??= food.userImageUrl ?? food.imageUrl;
    }

    final topTrigger = insight?.validTopTrigger;
    if (topTrigger != null && topTrigger.food.trim().isNotEmpty) {
      final key = normalize(topTrigger.food);
      final existingSignal = signals[key];
      if (existingSignal != null || _hasNegativeSignal(topTrigger.effects)) {
        final signal = existingSignal ?? signalFor(topTrigger.food);
        signal.impactCount = signal.impactCount < 1 ? 1 : signal.impactCount;
        signal
          ..addContext(topTrigger.effects)
          ..imageUrl ??= topTrigger.userImageUrl ?? topTrigger.imageUrl;
      }
    }

    final positiveFoodKeys = {
      for (final food in insight?.healingFoods ?? const <HealingFood>[]) normalize(food.name),
      for (final food in insight?.healingSummary?.foods ?? const <InsightFood>[]) normalize(food.name),
      for (final impact in insight?.foodImpacts ?? const <FoodImpact>[])
        if (_positiveImpactTypes.any(impact.impactType.toLowerCase().trim().contains)) normalize(impact.food),
    }..removeAll({
      for (final food in insight?.triggerFoods ?? const <TriggerFood>[]) normalize(food.name),
      if (topTrigger != null) normalize(topTrigger.food),
    });

    return Map.unmodifiable({
      for (final entry in signals.entries)
        if (entry.key.isNotEmpty && (!positiveFoodKeys.contains(entry.key) || (entry.value.impactCount > entry.value.patternCount ? entry.value.impactCount : entry.value.patternCount) >= 2))
          entry.key: NegativeFoodSignal(
            sourceName: entry.value.sourceName,
            context: entry.value.contexts.take(3).join('; '),
            occurrenceCount: entry.value.impactCount > entry.value.patternCount ? entry.value.impactCount : entry.value.patternCount,
            imageUrl: entry.value.imageUrl,
          ),
    });
  }

  static String normalize(String value) => value.toLowerCase().replaceAll(RegExp('[^a-z0-9]+'), ' ').trim();

  static bool _isNegativeImpact(FoodImpact impact) {
    final type = impact.impactType.toLowerCase().trim();
    if (_positiveImpactTypes.any(type.contains)) return false;
    if (_negativeImpactTypes.any(type.contains)) return true;
    return _hasNegativeSignal(impact.effect);
  }

  static bool _isNegativePattern(BodyPattern pattern) {
    final direction = pattern.impactDirection.toLowerCase().trim();
    if (const {'positive', 'supportive', 'healing', 'good'}.any(direction.contains)) {
      return false;
    }
    if (_negativeImpactTypes.any(direction.contains)) return true;
    return _hasNegativeSignal('${pattern.reaction} ${pattern.description} ${pattern.trigger}');
  }

  static bool _hasNegativeSignal(String text) {
    if (text.trim().isEmpty) return false;
    final cleaned = text.toLowerCase().replaceAll(RegExp('[’`´]'), "'");
    // Strip explicit negated claims like "no bloating", "without pain", "zero discomfort", "no reflux", "free of gas"
    final stripped = cleaned.replaceAll(RegExp(r'\b(?:no|without|zero|free of|denies|neither|nor)\s+[a-z\s]{1,20}\b'), '');
    final normalized = ' ${normalize(stripped)} ';
    return _negativeSignals.any((signal) => normalized.contains(' ${normalize(signal)} '));
  }

  static bool _isTimingOnlyPattern(BodyPattern pattern) {
    final key = normalize(pattern.trigger);
    return const {'late night eating', 'late dinners', 'earlier dinners'}.contains(key);
  }
}

class NegativeFoodSignal {
  const NegativeFoodSignal({required this.sourceName, required this.context, required this.occurrenceCount, this.imageUrl});

  final String sourceName;
  final String context;
  final int occurrenceCount;
  final String? imageUrl;
}

class _SignalBuilder {
  _SignalBuilder({required this.sourceName});

  final String sourceName;
  final Set<String> contexts = {};
  int impactCount = 0;
  int patternCount = 0;
  String? imageUrl;

  void addContext(String? value) {
    final context = value?.trim();
    if (context != null && context.isNotEmpty) contexts.add(context);
  }
}
