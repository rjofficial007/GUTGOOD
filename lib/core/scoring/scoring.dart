library;

/// Central scoring library for GutGood.
///
/// Contains all Dart-based scoring engines, score band classifications,
/// scanner score services, and user aggregate GutScore calculators.
///
/// Note: The AI LLM vision scoring prompt contract is defined in
/// `PromptFormattingRules.deterministicScoreBenchmarks` located in
/// `lib/core/ai/prompts/mode_prompts/prompt_formatting_rules.dart`.

export 'barcode_product_scorer.dart';
export 'photo_meal_scorer.dart';
export 'score_bands.dart';
export 'user_profile_scorer.dart';
