import 'package:gutgood/core/ai/prompts/mode_prompts/barcode_analysis_prompt.dart';
import 'package:gutgood/core/ai/prompts/mode_prompts/full_analysis_prompt.dart';
import 'package:gutgood/core/ai/prompts/mode_prompts/general_rules_prompt.dart';
import 'package:gutgood/core/ai/prompts/mode_prompts/ingredients_label_prompt.dart';
import 'package:gutgood/core/ai/prompts/mode_prompts/restaurant_menu_prompt.dart';
import 'package:gutgood/core/ai/prompts/mode_prompts/vision_safety_prompt.dart';
import 'package:gutgood/core/ai/prompts/schema_definitions.dart';

export 'package:gutgood/core/ai/prompts/mode_prompts/image_question_prompt.dart';
export 'package:gutgood/core/ai/prompts/mode_prompts/personalization_rules_prompt.dart';

class ModePrompts {
  ModePrompts._();

  /// Shared safety and evidence rules used by all vision modes.
  static String get _sharedRules => '${VisionSafetyPrompt.instruction}\n${GeneralRulesPrompt.analysisDiscipline}';

  /// The ONE place the structured-output contract is appended. VisionSafety no
  /// longer embeds typeRules, so schema + type rules appear exactly once in
  /// every composed vision prompt.
  static String get _schemaBundle => '${SchemaDefinitions.unifiedDataSchema}\n${SchemaDefinitions.typeRules}';

  /// 📸 MEAL SNAP MODE
  static String mealSnapInstruction() =>
      '''
$_sharedRules

VISION MODE: Complete Meal Analysis

${FullAnalysisPrompt.instruction}

$_schemaBundle
''';

  /// 🔍 INGREDIENT LABEL MODE
  static String ingredientLabelInstruction() =>
      '''
$_sharedRules

VISION MODE: Ingredient Label

${IngredientsLabelPrompt.scannerInstruction}

$_schemaBundle
''';

  /// 🍽️ RESTAURANT MENU MODE
  static String restaurantMenuInstruction() =>
      '''
$_sharedRules

VISION MODE: Restaurant Menu

${RestaurantMenuPrompt.instruction}

$_schemaBundle
''';

  /// 📦 BARCODE MODE
  static String barcodeAnalysisInstruction() =>
      '''
${BarcodeAnalysisPrompt.instruction}

$_schemaBundle
''';
}
