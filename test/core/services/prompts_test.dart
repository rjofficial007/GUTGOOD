import 'package:flutter_test/flutter_test.dart';
import 'package:gutgood/core/ai/prompts/mode_prompts/image_classification_prompt.dart';
import 'package:gutgood/core/ai/prompts/mode_prompts/intent_detection_prompt.dart';
import 'package:gutgood/core/ai/prompts/prompt_catalog.dart';
import 'package:gutgood/core/ai/prompts/schema_definitions.dart';
import 'package:gutgood/core/ai/protocol/ai_constants.dart';

void main() {
  group('Prompts.chatSystemInstruction', () {
    test('photo instructions preserve long dynamic context', () {
      final longContext = List.filled(
        30000,
        'complete-history-entry',
      ).join(' ');
      final prompts = [
        Prompts.chatSystemInstruction(
          userGoals: ['Balanced meals'],
          userSensitivities: ['Dairy'],
          mode: 'FOOD',
          intent: 'COMPLETE_ANALYSIS',
          historySummary: longContext,
        ),
        Prompts.visionAnalysisSystemInstruction(
          mode: 'FOOD',
          userGoals: [],
          userSensitivities: [],
        ),
      ];
      for (final prompt in prompts) {
        expect(prompt, contains('PURPOSE:'));
        expect(prompt, contains('The GutGood take:'));
      }
      expect(prompts.first, contains(longContext));
    });

    test('food photo analysis separates visible facts from estimates', () {
      final instruction = Prompts.visionAnalysisSystemInstruction(
        mode: 'FOOD',
        userGoals: [],
        userSensitivities: [],
      );

      expect(instruction, contains('VISION MODE: Complete Meal Analysis'));
      expect(instruction, contains('STRUCTURE (MANDATORY ORDER)'));
      expect(instruction, contains('For an identifiable food photo'));
      expect(instruction, contains('nutritionEstimated to true'));
      expect(instruction, contains('GutGood Rating: X/100'));
      expect(instruction, contains('"nutrients"'));
    });

    test(
      'unknown image mode uses the vision prompt and retains its structured output contract',
      () {
        final instruction = Prompts.chatSystemInstruction(
          userGoals: const [],
          userSensitivities: const [],
          mode: ImageMode.unknown,
          intent: UserIntent.generalImageAnalysis,
        );

        expect(instruction, contains('VISION MODE:'));
        expect(instruction, contains('Visual Context'));
        expect(instruction, contains('GUTGOOD_DATA'));
        expect(instruction, isNot(contains('Do NOT output a [GUTGOOD_DATA]')));
      },
    );

    test(
      'chat and scanner include portion and nutrition consistency rules in the existing contract',
      () {
        final instructions = [
          Prompts.chatSystemInstruction(
            userGoals: const [],
            userSensitivities: const [],
            intent: 'COMPLETE_ANALYSIS',
            mode: 'FOOD',
          ),
          Prompts.visionAnalysisSystemInstruction(
            mode: 'FOOD',
            userGoals: const [],
            userSensitivities: const [],
          ),
        ];

        for (final instruction in instructions) {
          expect(instruction, contains('exactly ONE [GUTGOOD_DATA] block'));
          expect(instruction, contains('GutGood Rating: X/100'));
          expect(instruction, contains('The GutGood take:'));
        }
      },
    );

    test(
      'injects the [GUTGOOD_DATA] JSON schema body exactly once for normal (non label/menu) turns',
      () {
        final instruction = Prompts.chatSystemInstruction(
          userGoals: const [],
          userSensitivities: const [],
          intent: 'COMPLETE_ANALYSIS',
          mode: 'FOOD',
        );

        final schemaBodyOccurrences = SchemaDefinitions.unifiedDataSchema
            .allMatches(instruction)
            .length;
        expect(
          schemaBodyOccurrences,
          1,
          reason:
              'The unified data JSON schema body must only be injected once per system prompt to avoid wasting tokens / confusing the model with a duplicated instruction.',
        );
      },
    );

    test(
      'does NOT inject the [GUTGOOD_DATA] JSON schema body for label/menu turns',
      () {
        final instruction = Prompts.chatSystemInstruction(
          userGoals: const [],
          userSensitivities: const [],
          intent: 'INGREDIENT_ANALYSIS',
          mode: 'INGREDIENTS_LABEL',
        );

        expect(instruction.contains('cycleInsight'), isFalse);
      },
    );

    test(
      'general Chat supports a symptom-only structured extraction without the full schema',
      () {
        final instruction = Prompts.chatSystemInstruction(
          userGoals: const [],
          userSensitivities: const [],
          intent: UserIntent.generalChat,
        );

        expect(instruction, isNot(contains('cycleInsight')));
        expect(instruction, contains('symptom-only exception'));
        expect(
          instruction,
          contains('If and only if the latest user message clearly reports'),
        );
        expect(instruction, contains('hypothetical or conditional cases'));
        expect(instruction, contains('metadata'));
        expect(instruction, contains('requiresPersistence'));
      },
    );

    test(
      'includes the controlled journal tag and optional time rules for structured meal turns',
      () {
        final instruction = Prompts.chatSystemInstruction(
          userGoals: const [],
          userSensitivities: const [],
          intent: 'COMPLETE_ANALYSIS',
          mode: 'FOOD',
        );

        expect(instruction, contains('time: ALWAYS ISO 8601 format string'));
        expect(
          instruction,
          contains(
            'The structured `swaps` array may contain up to 4 suitable alternatives',
          ),
        );
        expect(instruction, contains('"meal" object'));
        expect(instruction, contains('exactly ONE [GUTGOOD_DATA] block'));
      },
    );

    test(
      'shares swap relevance and evidence rules across chat and barcode prompts',
      () {
        final chatInstruction = Prompts.chatSystemInstruction(
          userGoals: const [],
          userSensitivities: const [],
          intent: 'MEAL_SWAPS',
          mode: 'FOOD',
        );
        final barcodeInstruction = Prompts.barcodeAnalysisSystemInstruction;

        expect(
          chatInstruction,
          contains(
            'up to 4 distinct alternatives that have not already been recommended',
          ),
        );
        expect(chatInstruction, contains('Do NOT manufacture a problem'));
        expect(
          barcodeInstruction,
          contains('top 10 most relevant ingredients'),
        );
        expect(
          barcodeInstruction.toLowerCase(),
          contains('open food facts product data'),
        );
      },
    );

    test(
      'renders pinned entities in the dynamic section; omits the block when empty',
      () {
        final withPins = Prompts.chatSystemInstruction(
          userGoals: const [],
          userSensitivities: const [],
          intent: 'COMPLETE_ANALYSIS',
          mode: 'FOOD',
          historySummary: 'old news',
          pinnedEntities: 'foods: Pizza',
        );

        expect(withPins, contains('PINNED ENTITIES'));
        expect(withPins, contains('foods: Pizza'));
        // After the dynamic-context marker (cacheable prefix untouched).
        expect(
          withPins.indexOf('PINNED ENTITIES'),
          greaterThan(withPins.indexOf('DYNAMIC CONTEXT')),
        );

        final withoutPins = Prompts.chatSystemInstruction(
          userGoals: const [],
          userSensitivities: const [],
          intent: 'COMPLETE_ANALYSIS',
          mode: 'FOOD',
        );

        expect(withoutPins, isNot(contains('PINNED ENTITIES')));
      },
    );

    test('renders latest meal context in the dynamic section when present', () {
      final withMeal = Prompts.chatSystemInstruction(
        userGoals: const [],
        userSensitivities: const [],
        intent: 'MEAL_RATING',
        mode: 'FOOD',
        latestMealContext:
            'Latest Meal/Scan: Grilled Salmon Salad\nGutGood Score: 88/100',
      );

      expect(withMeal, contains('LATEST MEAL / SCAN CONTEXT (active thread)'));
      expect(withMeal, contains('Latest Meal/Scan: Grilled Salmon Salad'));
      expect(
        withMeal.indexOf('Latest Meal/Scan: Grilled Salmon Salad'),
        greaterThan(withMeal.indexOf('DYNAMIC CONTEXT')),
      );

      final withoutMeal = Prompts.chatSystemInstruction(
        userGoals: const [],
        userSensitivities: const [],
        intent: 'MEAL_RATING',
        mode: 'FOOD',
      );
      expect(
        withoutMeal,
        isNot(contains('Latest Meal/Scan: Grilled Salmon Salad')),
      );
    });
  });

  group('Prompts.chatSystemInstruction — cacheability contract', () {
    /// Marker separating the cacheable static block from per-user/per-request
    /// values (see the ORDERING CONTRACT comment in prompts.dart).
    const dynamicMarker =
        '=================== DYNAMIC CONTEXT (not cacheable) ===================';

    test('places a cacheable static block before any per-user or per-request value', () {
      final instruction = Prompts.chatSystemInstruction(
        userGoals: const [],
        userSensitivities: const [],
        mode: 'FOOD',
        intent: 'COMPLETE_ANALYSIS',
      );

      expect(
        instruction.contains(dynamicMarker),
        isTrue,
        reason:
            'The dynamic-context marker is part of the ordering contract; keep it in sync with prompts.dart.',
      );

      final staticPrefix = instruction.substring(
        0,
        instruction.indexOf(dynamicMarker),
      );

      // OpenAI prompt caching only discounts identical prefixes of ~1024+ tokens.
      expect(
        staticPrefix.length,
        greaterThan(4096),
        reason:
            'The static prefix must exceed ~1024 tokens, otherwise every request pays full price for the schema.',
      );

      // Anything that changes per user or per request must live below the marker.
      for (final leak in const [
        'CURRENT TIME',
        'Health Goals',
        'Current Cycle Phase',
        'RECENT HISTORY SUMMARY',
      ]) {
        expect(
          staticPrefix.contains(leak),
          isFalse,
          reason:
              '"$leak" is dynamic and must not appear above the cacheable prefix.',
        );
      }
    });
  });

  test('vision prompts retain the old coaching format and data-block rules', () {
    for (final mode in ['FOOD', 'BARCODE']) {
      final prompt = Prompts.visionAnalysisSystemInstruction(
        mode: mode,
        userGoals: [],
        userSensitivities: [],
        cyclePhase: 'Luteal',
      );
      expect(prompt, contains('PURPOSE:'));
      expect(prompt, contains('exactly ONE [GUTGOOD_DATA] block'));
      expect(prompt, contains('cycleInsight'));
      if (mode == 'FOOD') {
        expect(prompt, contains('recognizable dish family'));
        expect(
          prompt,
          contains(
            'do not return an ingredient, topping, side, or unrelated dish as a full-meal swap',
          ),
        );
        expect(prompt, contains('Never invent gram amounts'));
        expect(prompt, contains('do not claim exact allergens or additives'));
      }
    }
    for (final mode in ['LABEL', 'MENU']) {
      final prompt = Prompts.visionAnalysisSystemInstruction(
        mode: mode,
        userGoals: [],
        userSensitivities: [],
        cyclePhase: 'Luteal',
      );
      expect(prompt, contains('PURPOSE:'));
      expect(prompt, contains('[GUTGOOD_DATA]'));
      if (mode == 'LABEL') {
        expect(prompt, contains('VISION MODE: Ingredient Label'));
        expect(prompt, contains('ATTACHED LABEL IMAGE OUTPUT (MANDATORY)'));
        expect(prompt, contains('scan.nutritionEstimated to false'));
      } else {
        expect(prompt, contains('VISION MODE: Restaurant Menu'));
        expect(prompt, contains('MENU HISTORY DATA'));
        expect(prompt, contains('scan.category to "menu"'));
      }
    }
  });

  test(
    'score prose and structured nutrition rules match the app-calculated display',
    () {
      final rating = Prompts.chatSystemInstruction(
        userGoals: const [],
        userSensitivities: const [],
        intent: 'MEAL_RATING',
        mode: 'FOOD',
      );
      final fullAnalysis = Prompts.chatSystemInstruction(
        userGoals: const [],
        userSensitivities: const [],
        intent: 'COMPLETE_ANALYSIS',
        mode: 'FOOD',
      );

      expect(rating, contains('2. Rating: **GutGood Rating: X/100**'));
      expect(fullAnalysis, contains('2. Rating: **GutGood Rating: X/100**'));
      expect(rating, contains('clear GutGood Rating (X/100)'));
      expect(
        fullAnalysis,
        contains('Prioritize the primary score and key takeaway first'),
      );
    },
  );

  test('food analysis requests complete structured data in one response', () {
    final prompt = Prompts.chatSystemInstruction(
      userGoals: const [],
      userSensitivities: const [],
      intent: 'COMPLETE_ANALYSIS',
      mode: 'FOOD',
    );

    expect(
      prompt,
      contains('Prioritize the primary score and key takeaway first'),
    );
    expect(prompt, contains('exactly ONE [GUTGOOD_DATA] block'));
    expect(prompt, contains('up to 4 distinct complete-dish alternatives'));
    expect(
      prompt,
      contains('If no change is warranted, omit the "swaps" key entirely'),
    );
    expect(prompt, contains('recognizable dish family'));
    expect(prompt, contains('complete-dish alternatives'));
    expect(prompt, contains('Keep “I’m seeing” unbolded'));
    expect(prompt, contains('I’m seeing **[Item 1] + [Item 2] + [Item 3].**'));
  });

  test(
    'score-producing prompts separate a real zero from missing or unsupported scores',
    () {
      final instructions = [
        Prompts.chatSystemInstruction(
          userGoals: const [],
          userSensitivities: const [],
          intent: UserIntent.completeAnalysis,
          mode: 'FOOD',
        ),
        Prompts.visionAnalysisSystemInstruction(
          mode: 'FOOD',
          userGoals: const [],
          userSensitivities: const [],
        ),
        Prompts.barcodeAnalysisSystemInstruction,
      ];

      for (final instruction in instructions) {
        expect(
          instruction,
          contains('Never use 0 as a missing-value/default marker'),
        );
        expect(
          instruction,
          contains(
            'Use the same GutGood criteria across camera, gallery, and chat images',
          ),
        );
        expect(instruction, contains('score null only'));
      }
      expect(
        instructions[1],
        isNot(contains('the number itself is not yours to author')),
        reason: 'The conflicting legacy instruction must be removed.',
      );
      expect(instructions[1], contains('nutritionEstimated to true'));
      expect(
        instructions[2],
        isNot(contains('Set "score" to 50 as a placeholder')),
      );
    },
  );

  group('Classifier vocabulary consistency', () {
    test('intent detection prompt lists every canonical UserIntent token', () {
      final instruction = IntentDetectionPrompt.instruction;
      for (final intent in UserIntent.all) {
        expect(
          instruction.contains(intent),
          isTrue,
          reason:
              'Intent "$intent" must be a documented category so the classifier can return it.',
        );
      }
    });

    test(
      'intent detection rules never recommend an invalid (non-vocabulary) token',
      () {
        final instruction = IntentDetectionPrompt.instruction;
        // Historical failure: the STRICT RULES ordered the model to return tokens
        // outside UserIntent.all, which _canonicalIntent silently downgraded to
        // COMPLETE_ANALYSIS. The rules may cite them as INVALID examples, but must
        // never present one as the token to use/return.
        for (final recommendation in const [
          'use `meal_overview`',
          'use `menu`',
          'use `full_analysis`',
          'use `health_assessment`',
          'return `meal_overview`',
          'return `menu`',
          'return `full_analysis`',
        ]) {
          expect(
            instruction.contains(recommendation),
            isFalse,
            reason:
                '"$recommendation" is not a UserIntent token and must not be recommended.',
          );
        }
      },
    );

    test(
      'image classification prompt covers every canonical UserIntent token',
      () {
        const instruction = ImageClassificationPrompt.instruction;
        for (final intent in UserIntent.all) {
          expect(
            instruction.contains(intent),
            isTrue,
            reason:
                'Intent "$intent" must be classifiable from photo turns too (e.g. symptom photos).',
          );
        }
      },
    );

    test(
      'image classification prompt covers every canonical ImageMode token',
      () {
        const instruction = ImageClassificationPrompt.instruction;
        for (final mode in ImageMode.all) {
          expect(
            instruction.contains(mode),
            isTrue,
            reason: 'ImageMode "$mode" must be a documented category.',
          );
        }
      },
    );
  });
}
