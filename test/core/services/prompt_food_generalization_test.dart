import 'package:flutter_test/flutter_test.dart';
import 'package:gutgood/core/ai/prompts/mode_prompts.dart';
import 'package:gutgood/core/ai/prompts/mode_prompts/barcode_analysis_prompt.dart';
import 'package:gutgood/core/ai/prompts/mode_prompts/cycle_sync_prompt.dart';
import 'package:gutgood/core/ai/prompts/mode_prompts/full_analysis_prompt.dart';
import 'package:gutgood/core/ai/prompts/mode_prompts/general_rules_prompt.dart';
import 'package:gutgood/core/ai/prompts/mode_prompts/image_classification_prompt.dart';
import 'package:gutgood/core/ai/prompts/mode_prompts/ingredients_label_prompt.dart';
import 'package:gutgood/core/ai/prompts/mode_prompts/intent_detection_prompt.dart';
import 'package:gutgood/core/ai/prompts/mode_prompts/meal_planning_prompt.dart';
import 'package:gutgood/core/ai/prompts/mode_prompts/meal_rating_prompt.dart';
import 'package:gutgood/core/ai/prompts/mode_prompts/meal_swaps_prompt.dart';
import 'package:gutgood/core/ai/prompts/mode_prompts/product_analysis_prompt.dart';
import 'package:gutgood/core/ai/prompts/mode_prompts/product_comparison_prompt.dart';
import 'package:gutgood/core/ai/prompts/mode_prompts/prompt_formatting_rules.dart';
import 'package:gutgood/core/ai/prompts/mode_prompts/restaurant_menu_prompt.dart';
import 'package:gutgood/core/ai/prompts/mode_prompts/summarization_prompt.dart';
import 'package:gutgood/core/ai/prompts/mode_prompts/symptom_analysis_prompt.dart';
import 'package:gutgood/core/ai/prompts/mode_prompts/unknown_vision_prompt.dart';
import 'package:gutgood/core/ai/prompts/mode_prompts/vision_safety_prompt.dart';
import 'package:gutgood/core/ai/prompts/prompt_catalog.dart';
import 'package:gutgood/core/ai/prompts/schema_definitions.dart';
import 'package:gutgood/core/ai/prompts/swap_recommendation_rules.dart';

/// Guards the food-generalization contract: prompts must work for any food,
/// cuisine, preparation state and packaging format, and must never encode a
/// short list of Western dishes as the model of "a meal".
///
/// These tests fail if an example dish is reintroduced into a prompt, if the
/// attribute-based scoring contract is dropped, or if a JSON key regresses.
void main() {
  final foodPrompts = <String, String>{
    'full analysis': FullAnalysisPrompt.instruction,
    'meal rating': MealRatingPrompt.instruction,
    'meal swaps': MealSwapsPrompt.instruction,
    'meal planning': MealPlanningPrompt.instruction,
    'restaurant menu': RestaurantMenuPrompt.instruction,
    'ingredients label': IngredientsLabelPrompt.instruction,
  };

  group('scoring is attribute-based, not food-name-based', () {
    test('the universal score contract is present and complete', () {
      const contract = PromptFormattingRules.deterministicScoreBenchmarks;
      expect(contract, contains('UNIVERSAL SCORE & PROCESSING CONTRACT'));
      expect(contract, contains('STEP 1 - EVIDENCE TIER'));
      expect(contract, contains('STEP 2 - NOVA GROUP FROM PHYSICAL STATE ALONE'));
      expect(contract, contains('COMPOSITE DISH ALGORITHM'));
      expect(contract, contains('SERVING BASIS'));
      expect(contract, contains('INVARIANCES'));
      expect(contract, contains('WHEN IDENTIFICATION FAILS'));
      expect(contract, contains('CATEGORY TABLE'));
      expect(contract, contains('Fresh vegetables'));
      expect(contract, contains('Ice cream'));
      expect(contract, contains('Salted crunchy snacks'));
      expect(contract, contains('Regular sugary soda'));
      expect(contract, contains('Fast-food meals'));
      expect(contract, contains('A5 beverage'));
    });

    test('scoring prompts inject the contract', () {
      for (final name in ['full analysis', 'meal rating']) {
        expect(foodPrompts[name]!, contains('UNIVERSAL SCORE & PROCESSING CONTRACT'), reason: '$name must score every food through the shared contract');
      }
    });

    test('cuisine and unfamiliarity are explicitly excluded as score inputs', () {
      const contract = PromptFormattingRules.deterministicScoreBenchmarks;
      expect(contract, contains('Cuisine is not processing'));
      expect(contract, contains('never scored lower for being unfamiliar'));
      expect(contract, contains('profile-independent'));
    });

    test('the score independence contract resolves the old contradiction', () {
      const full = FullAnalysisPrompt.instruction;
      expect(full, contains('SCORE INDEPENDENCE CONTRACT'));
      expect(full, contains('NEVER change `score` or `novaGroup`'));
      expect(SchemaDefinitions.typeRules, contains('score independence'));
    });
  });

  group('no hardcoded cuisine bias survives in output-bearing prompts', () {
    const bannedLiterals = <String>['paella', 'Toast with Jam', 'Tofu Scramble', 'Berry Chia', 'Berry Protein Oatmeal', 'Greek Yogurt', 'Subway', 'pepperoni', 'Corn/Tacos'];

    test('banned example dishes appear in no prompt', () {
      for (final entry in foodPrompts.entries) {
        for (final literal in bannedLiterals) {
          expect(entry.value.toLowerCase(), isNot(contains(literal.toLowerCase())), reason: '${entry.key} still contains the example literal "$literal"');
        }
      }
    });

    test('the shared swap rules carry no example dish', () {
      for (final literal in bannedLiterals) {
        expect(SwapRecommendationRules.shared.toLowerCase(), isNot(contains(literal.toLowerCase())), reason: 'swap rules still contain the example literal "$literal"');
      }
    });

    test('prompts tell the model not to echo prompt examples', () {
      expect(SwapRecommendationRules.shared, contains('NEVER ECHO THE EXAMPLES'));
    });
  });

  group('every food shape is representable', () {
    test('the inventory shapes cover single dishes, spreads, shared plates and drinks', () {
      const full = FullAnalysisPrompt.instruction;
      expect(full, contains('INVENTORY SHAPES'));
      expect(full, contains('ONE composed dish in a single vessel'));
      expect(full, contains('A spread of many small components'));
      expect(full, contains('A shared or family-style platter'));
      expect(full, contains('A drink'));
    });

    test('the image router accepts any edible subject, not a plated meal', () {
      const router = ImageClassificationPrompt.instruction;
      expect(router, contains('any edible or drinkable subject'));
      expect(router, contains('compartmented tiffins'));
      expect(router, contains('PRECEDENCE'));
      expect(router, contains('Calibrate confidence'));
    });

    test('unfamiliar dishes have a defined path instead of a guess', () {
      expect(FullAnalysisPrompt.instruction, contains('UNKNOWN OR UNCERTAIN DISH PROTOCOL'));
      expect(MealRatingPrompt.instruction, contains('NAME-ONLY RATINGS'));
    });

    test('beverages and single ingredients are in scope, not forced into a meal frame', () {
      expect(MealRatingPrompt.instruction, contains('ANY EDIBLE OR DRINKABLE SUBJECT IS VALID'));
      expect(MealSwapsPrompt.instruction, contains('SOURCE SCOPE'));
    });
  });

  group('sensitivities resolve by composition class', () {
    test('composition-class reasoning replaced the lookup table', () {
      for (final key in ['full analysis', 'meal swaps']) {
        expect(foodPrompts[key]!, contains('COMPOSITION CLASS'), reason: '$key must resolve ingredients by composition, not keyword');
      }
      expect(SwapRecommendationRules.shared, contains('SENSITIVITY MATCHING BY COMPOSITION, NOT BY WORD'));
    });

    test('false positives are explicitly ruled out', () {
      final text = '${SwapRecommendationRules.shared} ${FullAnalysisPrompt.instruction}'.toLowerCase();
      expect(text, contains('not dairy'));
      expect(text, contains('not gluten'));
      expect(text, contains('not a tree nut'));
    });

    test('never claims a food is safe for an allergy', () {
      expect(SwapRecommendationRules.shared, contains('Never describe a replacement as allergen-free'));
    });
  });

  group('swap behaviour degrades honestly', () {
    test('the ladder defines what happens when no same-family option exists', () {
      const rules = SwapRecommendationRules.shared;
      expect(rules, contains('SWAP LADDER'));
      expect(rules, contains('L1 Same dish family'));
      expect(rules, contains('L2 Same dish family'));
      expect(rules, contains('L3 Nearest structural neighbour'));
      expect(rules, contains('NEVER switch to an unrelated category'));
    });

    test('count is honest instead of padded', () {
      expect(SwapRecommendationRules.shared, contains('never invent a third to satisfy a count'));
    });

    test('physical state and eating context are preserved', () {
      expect(SwapRecommendationRules.shared, contains('PHYSICAL-STATE AND OCCASION PRESERVATION'));
    });
  });

  group('labels and menus are not assumed Western', () {
    test('label reading covers regional panels, compound ingredients and basis', () {
      final label = IngredientsLabelPrompt.instruction;
      expect(label, contains('LABEL READING RULES'));
      expect(label, contains('Compound ingredients'));
      expect(label, contains('Unreadable is not absent'));
      expect(label, contains('per 100 g'));
    });

    test('menu guidance covers diet marks, currencies and the no-fit case', () {
      const menu = RestaurantMenuPrompt.instruction;
      expect(menu, contains('INPUT HANDLING'));
      expect(menu, contains('Prices and units vary'));
      expect(menu, contains('nothing on the menu clearly fits'));
    });

    test('meal planning cannot default to one region or assume a goal', () {
      const planning = MealPlanningPrompt.instruction;
      expect(planning, contains('CONSTRAINTS THAT OVERRIDE DEFAULTS'));
      expect(planning, contains('Never assume a goal'));
      expect(planning, contains('recommend from within it'));
    });
  });

  group('output contract is unchanged', () {
    test('the tag, the rating string and the headers survive', () {
      for (final key in ['full analysis', 'meal rating', 'meal swaps']) {
        expect(foodPrompts[key]!, contains('GUTGOOD_DATA'));
        expect(foodPrompts[key]!, contains('The GutGood take:'));
      }
      // Swap mode deliberately omits the rating; the other two must keep it.
      for (final key in ['full analysis', 'meal rating']) {
        expect(foodPrompts[key]!, contains('GutGood Rating: X/100'));
      }
    });

    test('the JSON schema keys are untouched', () {
      final schema = SchemaDefinitions.unifiedDataSchema;
      for (final key in ['"productName"', '"foodType"', '"novaGroup"', '"nutrientLevels"', '"saturated-fat"', '"allergens"', '"ingredients"', '"cycleInsight"', '"swaps"', '"metadata"']) {
        expect(schema, contains(key), reason: 'schema key $key regressed');
      }
    });

    test('the allergen guidance spans the global regulated set', () {
      final rules = SchemaDefinitions.typeRules;
      for (final allergen in ['sesame', 'mustard', 'celery', 'lupin', 'sulphites', 'molluscs']) {
        expect(rules, contains(allergen), reason: 'allergen class $allergen missing');
      }
    });
  });

  group('the remaining prompts are food-general too', () {
    test('product prompts treat database gaps as gaps, not as negatives', () {
      for (final prompt in [BarcodeAnalysisPrompt.instruction, ProductAnalysisPrompt.instruction]) {
        expect(prompt, contains('PRODUCT-DATA QUALITY RULES'));
        expect(prompt, contains('never infer ingredients from the product name'));
        expect(prompt, contains('allergen-free'));
      }
      expect(BarcodeAnalysisPrompt.instruction, contains('E-numbers and regional INS numbers'));
    });

    test('comparison normalises before it crowns a winner', () {
      const comparison = ProductComparisonPrompt.instruction;
      expect(comparison, contains('COMPARISON DISCIPLINE'));
      expect(comparison, contains('NORMALISE FIRST'));
      expect(comparison, contains('INCOMPARABLE DATA IS NOT A TIE'));
      expect(comparison, contains('Too Close to Call'));
      expect(comparison, isNot(contains('**The Winner: [Product Name]**')));
    });

    test('symptom analysis may conclude that no food is to blame', () {
      const symptom = SymptomAnalysisPrompt.instruction;
      expect(symptom, contains('NON-FOOD FACTORS'));
      expect(symptom, contains('Nothing in your recent logs points to one clear cause'));
      expect(symptom, contains('6 to 48 hours'));
    });

    test('image question mode uses the inventory shapes and no dish example', () {
      const imageQuestion = ImageQuestionPrompt.instruction;
      expect(imageQuestion, contains('spread of many small components'));
      expect(imageQuestion, isNot(contains('"foodType": "Pizza"')));
      expect(imageQuestion, contains('neutral vessel or utensil emoji'));
    });

    test('unknown vision mode can say the subject is not food', () {
      const unknown = UnknownVisionPrompt.instruction;
      expect(unknown, contains('non_food'));
      expect(unknown, contains('never invent a nutritional angle'));
    });

    test('vision safety carries the global allergen range', () {
      final safety = VisionSafetyPrompt.instruction;
      for (final allergen in ['molluscs', 'sulphites', 'sesame', 'lupin']) {
        expect(safety, contains(allergen), reason: 'vision safety missing $allergen');
      }
      expect(safety, contains('Never score an unfamiliar'));
    });

    test('the rolling summary preserves dish names verbatim', () {
      const summary = SummarizationPrompt.instruction;
      expect(summary, contains('FOOD NAME FIDELITY'));
      expect(summary, contains('Never translate'));
    });

    test('intent detection is language-agnostic and covers drinks', () {
      final intent = IntentDetectionPrompt.instruction;
      expect(intent, contains('LANGUAGE: classify on meaning'));
      expect(intent, contains('BEVERAGES AND SINGLE INGREDIENTS'));
      expect(intent, contains('AMBIGUOUS NAMES'));
    });

    test('personalization no longer mandates exactly three swaps', () {
      final personalization = PersonalizationRulesPrompt.build(sensitivities: ['Dairy']);
      expect(personalization, contains('EVERY SWAP MUST BE SENSITIVITY COMPLIANT'));
      expect(personalization, contains('RESOLVE BY COMPOSITION, NOT KEYWORD'));
      expect(personalization, isNot(contains('ALL 3 SWAPS MUST BE 100% SENSITIVITY COMPLIANT')));
    });

    test('cycle pairings are derived from the gap and stay cuisine-plausible', () {
      const cycle = CycleSyncPrompt.scanInstruction;
      expect(cycle, contains('DERIVE PAIRINGS FROM THE GAP'));
      expect(cycle, contains('CUISINE PLAUSIBILITY'));
      expect(cycle, isNot(contains('Spinach & arugula salad')));
    });

    test('the global rules state the food-first scope', () {
      expect(GeneralRulesPrompt.analysisDiscipline, contains('FOOD-FIRST SCOPE'));
      expect(GeneralRulesPrompt.visionCapability, contains('Inventory by the shape the image actually shows'));
    });
  });

  group('no duplicated text inside a single composed prompt', () {
    List<String> composed() => <String>[
      ModePrompts.mealSnapInstruction(),
      ModePrompts.ingredientLabelInstruction(),
      ModePrompts.restaurantMenuInstruction(),
      ModePrompts.barcodeAnalysisInstruction(),
      Prompts.chatSystemInstruction(mode: 'FOOD', intent: 'COMPLETE_ANALYSIS', hasImage: true),
      Prompts.chatSystemInstruction(intent: 'MEAL_RATING'),
      Prompts.chatSystemInstruction(intent: 'SWAP_REQUEST'),
    ];

    /// Paragraphs long enough that a repeat is a real duplication, not a
    /// shared one-line constant.
    List<String> paragraphs(String text) => text.split(RegExp(r'\n\s*\n')).map((p) => p.replaceAll(RegExp(r'\s+'), ' ').trim()).where((p) => p.length >= 90).toList();

    test('no long paragraph appears twice in one prompt', () {
      for (final prompt in composed()) {
        final seen = <String>{};
        final duplicates = <String>[];
        for (final paragraph in paragraphs(prompt)) {
          if (!seen.add(paragraph)) {
            duplicates.add(paragraph.length > 70 ? paragraph.substring(0, 70) : paragraph);
          }
        }
        expect(duplicates, isEmpty, reason: 'duplicated paragraphs: $duplicates');
      }
    });

    test('the structured-output contract is injected exactly once', () {
      const typeRulesMarker = 'scan.nutrientLevels: STRICTLY MANDATORY';
      for (final prompt in composed()) {
        expect(typeRulesMarker.allMatches(prompt).length, lessThanOrEqualTo(1), reason: 'schema type rules injected more than once');
      }
      // Every scanner prompt carries the structured contract exactly once.
      for (final prompt in [ModePrompts.mealSnapInstruction(), ModePrompts.ingredientLabelInstruction(), ModePrompts.restaurantMenuInstruction(), ModePrompts.barcodeAnalysisInstruction()]) {
        expect(typeRulesMarker.allMatches(prompt).length, 1);
      }
    });

    test('the score contract is stated once per scoring prompt', () {
      for (final prompt in [
        ModePrompts.mealSnapInstruction(),
        Prompts.chatSystemInstruction(mode: 'FOOD', intent: 'COMPLETE_ANALYSIS', hasImage: true),
        Prompts.chatSystemInstruction(intent: 'MEAL_RATING'),
      ]) {
        expect('UNIVERSAL SCORE & PROCESSING CONTRACT'.allMatches(prompt).length, 1);
      }
    });

    test('the header rule is stated once, not per header', () {
      for (final prompt in composed()) {
        expect('STRICT HEADER RULE'.allMatches(prompt).length, lessThanOrEqualTo(1));
      }
    });
  });
}
