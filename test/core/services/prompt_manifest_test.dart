import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gutgood/core/ai/prompts/mode_prompts/barcode_analysis_prompt.dart';
import 'package:gutgood/core/ai/prompts/mode_prompts/cycle_sync_prompt.dart';
import 'package:gutgood/core/ai/prompts/mode_prompts/full_analysis_prompt.dart';
import 'package:gutgood/core/ai/prompts/mode_prompts/general_rules_prompt.dart';
import 'package:gutgood/core/ai/prompts/mode_prompts/health_assessment_prompt.dart';
import 'package:gutgood/core/ai/prompts/mode_prompts/image_classification_prompt.dart';
import 'package:gutgood/core/ai/prompts/mode_prompts/image_question_prompt.dart';
import 'package:gutgood/core/ai/prompts/mode_prompts/informational_chat_prompt.dart';
import 'package:gutgood/core/ai/prompts/mode_prompts/ingredients_label_prompt.dart';
import 'package:gutgood/core/ai/prompts/mode_prompts/intent_detection_prompt.dart';
import 'package:gutgood/core/ai/prompts/mode_prompts/meal_planning_prompt.dart';
import 'package:gutgood/core/ai/prompts/mode_prompts/meal_rating_prompt.dart';
import 'package:gutgood/core/ai/prompts/mode_prompts/meal_swaps_prompt.dart';
import 'package:gutgood/core/ai/prompts/mode_prompts/personalization_rules_prompt.dart';
import 'package:gutgood/core/ai/prompts/mode_prompts/product_analysis_prompt.dart';
import 'package:gutgood/core/ai/prompts/mode_prompts/product_comparison_prompt.dart';
import 'package:gutgood/core/ai/prompts/mode_prompts/prompt_formatting_rules.dart';
import 'package:gutgood/core/ai/prompts/mode_prompts/restaurant_menu_prompt.dart';
import 'package:gutgood/core/ai/prompts/mode_prompts/schema_definitions.dart';
import 'package:gutgood/core/ai/prompts/mode_prompts/summarization_prompt.dart';
import 'package:gutgood/core/ai/prompts/mode_prompts/swap_recommendation_rules.dart';
import 'package:gutgood/core/ai/prompts/mode_prompts/symptom_analysis_prompt.dart';
import 'package:gutgood/core/ai/prompts/mode_prompts/unknown_vision_prompt.dart';
import 'package:gutgood/core/ai/prompts/mode_prompts/vision_safety_prompt.dart';
import 'package:gutgood/core/ai/prompts/mode_prompts/weight_support_prompt.dart';
import 'package:gutgood/core/ai/prompts/schema_definitions.dart';
import 'package:gutgood/core/ai/prompts/swap_recommendation_rules.dart';

/// The `prompts/` folder is generated from the Dart sources by
/// `prompt-audit/export_prompts.py`. This test closes the loop: it recomputes
/// each document's fingerprint from the live Dart constants and fails when a
/// prompt was edited without re-exporting, so `prompts/` can never drift from
/// what the app actually sends to the model.
///
/// Fingerprints are FNV-style over UTF-16 code units (the same thing
/// `String.codeUnits` yields) so a document generated on any machine hashes
/// identically to the value computed here.
int _fingerprint(String text) {
  var hash = 0;
  for (final unit in text.codeUnits) {
    hash = (hash * 31 + unit) & 0x3FFFFFFF;
  }
  return hash;
}

/// Prompts whose exported text is the value of a Dart constant.
final Map<String, String> _dartSource = <String, String>{
    'shared.identity': GeneralRulesPrompt.identity,
    'shared.vision_capability': GeneralRulesPrompt.visionCapability,
    'shared.core_philosophy': GeneralRulesPrompt.corePhilosophy,
    'shared.safety_rules': GeneralRulesPrompt.safetyRules,
    'shared.pattern_engine': GeneralRulesPrompt.patternEngineRules,
    'shared.analysis_discipline': GeneralRulesPrompt.analysisDiscipline,
    'shared.strict_formatting_rules': GeneralRulesPrompt.strictFormattingRules,
    'shared.formatting_rules': PromptFormattingRules.sharedHeader,
    'shared.score_contract': PromptFormattingRules.deterministicScoreBenchmarks,
    'shared.swap_contract': SwapRecommendationRules.shared,
    'shared.personalization_rules': PersonalizationRulesPrompt.instruction,
    'shared.cycle_sync': CycleSyncPrompt.scanInstruction,
    'shared.output_schema': SchemaDefinitions.unifiedDataSchema,
    'shared.schema_rules': SchemaDefinitions.typeRules,
    'shared.ingredient_schema': SchemaDefinitions.ingredientSchema,
    'shared.retry_instructions': SchemaDefinitions.scoreRetryInstruction +
      '\n---\n' +
      SchemaDefinitions.scanMetricsRetryInstruction,
    'mode.meal_snap': FullAnalysisPrompt.instruction,
    'mode.meal_rating': MealRatingPrompt.instruction,
    'mode.meal_swaps': MealSwapsPrompt.instruction,
    'mode.meal_planning': MealPlanningPrompt.instruction,
    'mode.health_assessment': HealthAssessmentPrompt.instruction,
    'mode.symptom_analysis': SymptomAnalysisPrompt.instruction,
    'mode.restaurant_menu': RestaurantMenuPrompt.instruction,
    'mode.ingredients_label': IngredientsLabelPrompt.scannerInstruction,
    'mode.barcode_analysis': BarcodeAnalysisPrompt.instruction,
    'mode.product_analysis': ProductAnalysisPrompt.instruction,
    'mode.product_comparison': ProductComparisonPrompt.instruction,
    'mode.image_question': ImageQuestionPrompt.instruction,
    'mode.unknown_vision': UnknownVisionPrompt.instruction,
    'mode.weight_support': WeightSupportPrompt.instruction,
    'mode.summarization': SummarizationPrompt.instruction,
    'mode.vision_safety': VisionSafetyPrompt.instruction,
    'mode.info_foodQuestion': InformationalChatPrompt.foodQuestion,
    'mode.info_generalChat': InformationalChatPrompt.generalChat,
    'mode.info_generalImageAnalysis': InformationalChatPrompt.generalImageAnalysis,
    'router.image_classifier': ImageClassificationPrompt.instruction,
    'router.intent_classifier': IntentDetectionPrompt.instruction,
};

void main() {
  final manifestFile = File('prompts/MANIFEST.json');
  final promptDir = Directory('prompts');

  late Map<String, Map<String, dynamic>> manifest;

  setUpAll(() {
    expect(
      manifestFile.existsSync(),
      isTrue,
      reason: 'prompts/ is missing — run: python3 prompt-audit/export_prompts.py',
    );
    final decoded = jsonDecode(manifestFile.readAsStringSync()) as Map<String, dynamic>;
    final entries = (decoded['prompts'] as List<dynamic>).cast<Map<String, dynamic>>();
    manifest = {for (final e in entries) e['id'] as String: e};
  });

  test('every manifest entry points at a document that exists', () {
    expect(manifest, isNotEmpty);
    for (final entry in manifest.entries) {
      final file = File('${promptDir.path}/${entry.value['file']}');
      expect(file.existsSync(), isTrue,
          reason: 'missing document for ${entry.key}: ${entry.value['file']}');
      expect(file.readAsStringSync(), isNotEmpty, reason: 'empty document: ${entry.key}');
    }
  });

  test('manifest covers every prompt the app can send', () {
    for (final id in _dartSource.keys) {
      expect(manifest.containsKey(id), isTrue,
          reason: 'prompt $id is composed by the app but has no document');
    }
    expect(_dartSource.length + 12, manifest.length,
        reason: 'expected 12 generated docs (7 inline catalog blocks + 5 assembly '
            'documents) on top of the ${_dartSource.length} source-backed documents');
  });

  test('fingerprints match the live Dart prompt constants', () {
    for (final entry in _dartSource.entries) {
      final doc = manifest[entry.key]!;
      final text = entry.value.replaceAll(RegExp(r'^\n+'), '').replaceAll(RegExp(r'\n+$'), '');
      expect(_fingerprint(text), doc['fingerprint'],
          reason: 'prompt ${entry.key} changed but prompts/ was not regenerated — '
              'run: python3 prompt-audit/export_prompts.py');
      expect(text.length, doc['chars'],
          reason: 'character count drift for ${entry.key}');
    }
  });

  test('no generated document ships an unresolved interpolation', () {
    final placeholder = RegExp(r'\$\{?[A-Za-z_]');
    for (final file in promptDir.listSync(recursive: true).whereType<File>()) {
      if (!file.path.endsWith('.md')) continue;
      String? hit;
      for (final line in file.readAsLinesSync()) {
        if (placeholder.hasMatch(line)) {
          hit = line;
          break;
        }
      }
      expect(hit, isNull,
          reason: '${file.path} still contains a Dart interpolation placeholder: $hit');
    }
  });
}
