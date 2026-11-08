import 'package:flutter_test/flutter_test.dart';
import 'package:gutgood/core/ai/prompts/ai_personalization_context.dart';
import 'package:gutgood/core/ai/prompts/prompt_catalog.dart';

void main() {
  group('AiPersonalizationContext', () {
    test('includes clean relevant food-analysis context and enabled phase', () {
      final context = const AiPersonalizationContext(
        goals: ['  Better energy ', 'better energy'],
        sensitivities: ['Dairy'],
        lifestyle: ['Gym'],
        cyclePhase: ' Luteal Phase ',
        cycleSyncEnabled: true,
      ).toMap(use: AiPersonalizationUse.foodAnalysis);

      expect(context, {
        'goals': ['Better energy'],
        'sensitivities': ['Dairy'],
        'lifestyle': ['Gym'],
        'cycle_sync_enabled': true,
        'cycle_phase': 'Luteal Phase',
      });
    });

    test('omits cycle data when disabled or phase is not selected', () {
      for (final context in [
        const AiPersonalizationContext(
          goals: ['Better energy'],
          cyclePhase: 'Luteal Phase',
        ),
        const AiPersonalizationContext(
          goals: ['Better energy'],
          cyclePhase: 'Not specified',
          cycleSyncEnabled: true,
        ),
      ]) {
        expect(context.toMap(use: AiPersonalizationUse.foodAnalysis), {
          'goals': ['Better energy'],
        });
      }
    });

    test('omits all profile data from unrelated general chat', () {
      const context = AiPersonalizationContext(
        goals: ['Better energy'],
        sensitivities: ['Dairy'],
        lifestyle: ['Gym'],
        cyclePhase: 'Luteal Phase',
        cycleSyncEnabled: true,
      );

      expect(context.toMap(use: AiPersonalizationUse.general), isEmpty);
      expect(context.render(use: AiPersonalizationUse.general), isEmpty);
    });

    test('label context only includes goal and sensitivity fields', () {
      const context = AiPersonalizationContext(
        goals: ['Cleaner eating'],
        sensitivities: ['Gluten'],
        lifestyle: ['Gym'],
        cyclePhase: 'Follicular Phase',
        cycleSyncEnabled: true,
      );

      expect(context.toMap(use: AiPersonalizationUse.labelAnalysis), {
        'goals': ['Cleaner eating'],
        'sensitivities': ['Gluten'],
      });
    });
  });

  group('prompt personalization routing', () {
    test(
      'food scans receive selected goals, sensitivities, lifestyle, and phase',
      () {
        final prompt = Prompts.visionAnalysisSystemInstruction(
          mode: 'FOOD',
          userGoals: const ['Better energy'],
          userSensitivities: const ['Dairy'],
          userLifestyle: const ['Gym'],
          cyclePhase: 'Luteal Phase',
        );

        expect(prompt, contains('"goals":["Better energy"]'));
        expect(prompt, contains('"sensitivities":["Dairy"]'));
        expect(prompt, contains('"lifestyle":["Gym"]'));
        expect(prompt, contains('"cycle_phase":"Luteal Phase"'));
        expect(prompt, contains('CYCLE INSIGHT REQUIREMENT:'));
        expect(prompt, isNot(contains('USER PROFILE')));
      },
    );

    test(
      'label and menu prompts receive only their relevant profile fields',
      () {
        final label = Prompts.visionAnalysisSystemInstruction(
          mode: 'LABEL',
          userGoals: const ['Cleaner eating'],
          userSensitivities: const ['Gluten'],
          userLifestyle: const ['Gym'],
          cyclePhase: 'Luteal Phase',
        );
        expect(label, contains('"sensitivities":["Gluten"]'));
        expect(label, contains('"goals":["Cleaner eating"]'));
        expect(label, isNot(contains('"lifestyle"')));
        expect(label, isNot(contains('"cycle_phase"')));
        expect(label, isNot(contains('CYCLE INSIGHT REQUIREMENT:')));

        final menu = Prompts.visionAnalysisSystemInstruction(
          mode: 'MENU',
          userGoals: const ['Better energy'],
          userSensitivities: const ['Peanuts'],
          userLifestyle: const ['Active'],
          cyclePhase: 'Ovulatory Phase',
        );
        expect(menu, contains('"sensitivities":["Peanuts"]'));
        expect(menu, contains('"lifestyle":["Active"]'));
        expect(menu, contains('"cycle_phase":"Ovulatory Phase"'));
        expect(menu, isNot(contains('CYCLE INSIGHT REQUIREMENT:')));
      },
    );

    test(
      'barcode product prompt uses profile and history only when available',
      () {
        final prompt = Prompts.productAnalysisPrompt(
          productData: const {'name': 'Yogurt'},
          userGoals: const ['Better digestion'],
          userSensitivities: const ['Dairy'],
          userLifestyle: const [],
          cyclePhase: 'Not specified',
          historySummary: 'The user often asks about lactose-free options.',
        );

        expect(prompt, contains('"goals":["Better digestion"]'));
        expect(prompt, contains('"sensitivities":["Dairy"]'));
        expect(prompt, isNot(contains('"cycle_phase"')));
        expect(prompt, contains('RELEVANT PRIOR CHAT SUMMARY'));
        expect(
          prompt,
          contains('"The user often asks about lactose-free options."'),
        );
      },
    );

    test('unrelated general chat does not receive the user profile', () {
      final prompt = Prompts.chatSystemInstruction(
        userGoals: const ['Better energy'],
        userSensitivities: const ['Dairy'],
        userLifestyle: const ['Gym'],
        cyclePhase: 'Luteal Phase',
        intent: 'GENERAL_CHAT',
      );

      expect(prompt, isNot(contains('USER PERSONALIZATION DATA')));
      expect(prompt, isNot(contains('Better energy')));
      expect(prompt, isNot(contains('Luteal Phase')));
    });

    test(
      'general image questions do not receive profile or cycle instructions',
      () {
        final prompt = Prompts.chatSystemInstruction(
          userGoals: const ['Better energy'],
          userSensitivities: const ['Dairy'],
          userLifestyle: const ['Gym'],
          cyclePhase: 'Luteal Phase',
          intent: 'GENERAL_IMAGE_ANALYSIS',
          mode: 'UNKNOWN',
          hasImage: true,
        );

        expect(prompt, isNot(contains('USER PERSONALIZATION DATA')));
        expect(prompt, isNot(contains('Luteal Phase')));
        expect(prompt, isNot(contains('CYCLE INSIGHT REQUIREMENT:')));
      },
    );

    test('unrelated chat omits phase-specific scan instructions', () {
      final prompt = Prompts.chatSystemInstruction(
        userGoals: const [],
        userSensitivities: const [],
        cyclePhase: 'Ovulatory Phase',
        intent: 'GENERAL_CHAT',
      );

      expect(prompt, isNot(contains('Ovulatory Phase')));
      expect(prompt, isNot(contains('CYCLE INSIGHT REQUIREMENT:')));
    });

    test(
      'symptom and swap intents use profile context without forcing claims',
      () {
        const goals = ['Less bloating'];
        const sensitivities = ['Dairy'];
        const lifestyle = ['Gym focused'];
        const phase = 'Menstrual Phase';

        final symptomPrompt = Prompts.chatSystemInstruction(
          userGoals: goals,
          userSensitivities: sensitivities,
          userLifestyle: lifestyle,
          cyclePhase: phase,
          intent: 'SYMPTOM_ANALYSIS',
        );
        expect(symptomPrompt, contains('"goals":["Less bloating"]'));
        expect(symptomPrompt, contains('"sensitivities":["Dairy"]'));
        expect(symptomPrompt, contains('"cycle_phase":"Menstrual Phase"'));
        expect(symptomPrompt, contains('never force a phase connection'));

        final swapsPrompt = Prompts.chatSystemInstruction(
          userGoals: goals,
          userSensitivities: sensitivities,
          userLifestyle: lifestyle,
          cyclePhase: phase,
          intent: 'MEAL_SWAPS',
        );
        expect(swapsPrompt, contains('"goals":["Less bloating"]'));
        expect(swapsPrompt, contains('"sensitivities":["Dairy"]'));
        expect(swapsPrompt, contains('"lifestyle":["Gym focused"]'));
        expect(swapsPrompt, contains('"cycle_phase":"Menstrual Phase"'));
      },
    );

    test(
      'insight context includes cycle only when profile has enabled phase',
      () {
        const enabledProfile = AiPersonalizationContext(
          goals: ['Better energy'],
          lifestyle: ['Active'],
          cyclePhase: 'Ovulatory Phase',
          cycleSyncEnabled: true,
        );
        const disabledProfile = AiPersonalizationContext(
          goals: ['Better energy'],
          lifestyle: ['Active'],
          cyclePhase: 'Ovulatory Phase',
          cycleSyncEnabled: false,
        );

        expect(
          enabledProfile.toMap(use: AiPersonalizationUse.insight),
          containsPair('cycle_phase', 'Ovulatory Phase'),
        );
        expect(
          disabledProfile.toMap(use: AiPersonalizationUse.insight),
          isNot(contains('cycle_phase')),
        );
      },
    );

    test('same food task receives distinct context for different profiles', () {
      String promptFor({
        required List<String> goals,
        required List<String> sensitivities,
        required List<String> lifestyle,
      }) => Prompts.visionAnalysisSystemInstruction(
        mode: 'FOOD',
        userGoals: goals,
        userSensitivities: sensitivities,
        userLifestyle: lifestyle,
      );

      final digestionProfile = promptFor(
        goals: const ['Better digestion'],
        sensitivities: const ['Dairy'],
        lifestyle: const ['Mostly sedentary'],
      );
      final energyProfile = promptFor(
        goals: const ['Better energy'],
        sensitivities: const [],
        lifestyle: const ['Active'],
      );

      expect(digestionProfile, contains('"goals":["Better digestion"]'));
      expect(digestionProfile, contains('"sensitivities":["Dairy"]'));
      expect(energyProfile, contains('"goals":["Better energy"]'));
      expect(energyProfile, contains('"lifestyle":["Active"]'));
      expect(energyProfile, isNot(contains('"sensitivities"')));
    });
  });
}
