import 'package:gutgood/core/ai/prompts/mode_prompts/full_analysis_prompt.dart';

/// Meal recognition uses the same evidence, nutrition, formatting, and schema
/// contract as a complete food-photo analysis.
class MealSnapPrompt {
  MealSnapPrompt._();

  static String get instruction => FullAnalysisPrompt.instruction;
}
