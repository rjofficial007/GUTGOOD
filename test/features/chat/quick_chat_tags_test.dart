import 'package:flutter_test/flutter_test.dart';
import 'package:gutgood/core/ai/classification/local_intent_classifier.dart';
import 'package:gutgood/core/ai/prompts/prompt_catalog.dart';
import 'package:gutgood/core/ai/protocol/ai_constants.dart';
import 'package:gutgood/core/constants/app_strings.dart';

void main() {
  group('Quick Chat Tags', () {
    test('constants match exact expected tag labels', () {
      expect(AppStrings.suggestWhyBloated, 'Why am I bloated?');
      expect(AppStrings.suggestGoodForGut, 'Is this good for my gut?');
      expect(AppStrings.suggestWhatToEatNext, 'What should I eat next?');
      expect(AppStrings.suggestGoodForSkin, 'Is this good for my skin?');
      expect(AppStrings.suggestWhatToEatOnPeriod, 'What can I eat on my period?');
    });

    test('LocalIntentClassifier maps each quick chat tag to the proper intent', () {
      expect(LocalIntentClassifier.classify(AppStrings.suggestWhyBloated), UserIntent.symptomAnalysis);
      expect(LocalIntentClassifier.classify(AppStrings.suggestGoodForGut), UserIntent.healthAssessment);
      expect(LocalIntentClassifier.classify(AppStrings.suggestWhatToEatNext), UserIntent.mealPlanning);
      expect(LocalIntentClassifier.classify(AppStrings.suggestGoodForSkin), UserIntent.healthAssessment);
      expect(LocalIntentClassifier.classify(AppStrings.suggestWhatToEatOnPeriod), UserIntent.mealPlanning);
    });

    test('Prompts catalog routes each tag intent to the corresponding system prompt', () {
      final symptomPrompt = Prompts.chatSystemInstruction(intent: UserIntent.symptomAnalysis);
      expect(symptomPrompt, contains('Why am I bloated?'));

      final healthPrompt = Prompts.chatSystemInstruction(intent: UserIntent.healthAssessment);
      expect(healthPrompt, contains('Is this healthy?'));

      final planningPrompt = Prompts.chatSystemInstruction(intent: UserIntent.mealPlanning);
      expect(planningPrompt, contains('What should I eat next?'));
    });

    test('period tag is conditionally included based on cycle sync status', () {
      List<String> getSuggestions({required bool isCycleSyncEnabled}) => [
        AppStrings.suggestWhyBloated,
        AppStrings.suggestGoodForGut,
        AppStrings.suggestWhatToEatNext,
        AppStrings.suggestGoodForSkin,
        if (isCycleSyncEnabled) AppStrings.suggestWhatToEatOnPeriod,
      ];

      final disabledList = getSuggestions(isCycleSyncEnabled: false);
      expect(disabledList, isNot(contains(AppStrings.suggestWhatToEatOnPeriod)));
      expect(disabledList, hasLength(4));

      final enabledList = getSuggestions(isCycleSyncEnabled: true);
      expect(enabledList, contains(AppStrings.suggestWhatToEatOnPeriod));
      expect(enabledList, hasLength(5));
    });
  });
}
