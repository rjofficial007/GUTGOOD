import 'package:flutter_test/flutter_test.dart';
import 'package:gutgood/core/ai/prompts/ai_personalization_context.dart';
import 'package:gutgood/core/models/user/ai_preferences.dart';

void main() {
  group('AiPersonalizationContext', () {
    test('returns an empty cache context when no profile data is supplied', () {
      const context = AiPersonalizationContext();
      expect(context.toCacheMap(use: AiPersonalizationUse.general), isEmpty);
      expect(context.toCacheMap(use: AiPersonalizationUse.foodAnalysis), isEmpty);
    });

    test('includes response preferences in every cache context', () {
      const prefs = AiPreferences(detailLevel: 'concise', tone: 'Direct & Practical', standingNotes: ['Always mention fiber content']);
      const context = AiPersonalizationContext(aiPreferences: prefs);

      for (final use in AiPersonalizationUse.values) {
        final cacheContext = context.toCacheMap(use: use);
        expect(cacheContext['detail_level'], 'concise');
        expect(cacheContext['tone'], 'direct & practical');
        expect(cacheContext['standing_notes'], ['Always mention fiber content']);
        expect(cacheContext['detail_guidance'], contains('Be concise'));
        expect(cacheContext['tone_guidance'], contains('Direct and practical'));
      }
    });

    test('omits preference values that are empty or invalid', () {
      const prefs = AiPreferences(detailLevel: 'standard', tone: '', standingNotes: []);
      final cacheContext = const AiPersonalizationContext(aiPreferences: prefs).toCacheMap(use: AiPersonalizationUse.general);

      expect(cacheContext['detail_level'], 'standard');
      expect(cacheContext, contains('detail_guidance'));
      expect(cacheContext, isNot(contains('tone')));
      expect(cacheContext, isNot(contains('standing_notes')));
    });

    test('profile fields are scoped by task while preferences always apply', () {
      const context = AiPersonalizationContext(
        goals: ['Gut health'],
        sensitivities: ['Dairy'],
        lifestyle: ['Gym focused'],
        cyclePhase: 'Ovulatory',
        cycleSyncEnabled: true,
        aiPreferences: AiPreferences(tone: 'Warm & Encouraging'),
      );

      final food = context.toCacheMap(use: AiPersonalizationUse.foodAnalysis);
      expect(food['goals'], ['Gut health']);
      expect(food['sensitivities'], ['Dairy']);
      expect(food['cycle_phase'], 'Ovulatory');

      final general = context.toCacheMap(use: AiPersonalizationUse.general);
      expect(general, isNot(contains('goals')));
      expect(general['tone'], 'warm & encouraging');
    });

    test('AiPreferences.fromMap tolerates missing or malformed values', () {
      final prefs = AiPreferences.fromMap(const {});
      expect(prefs.detailLevel, AiPreferences.defaultDetailLevel);
      expect(prefs.tone, AiPreferences.defaultTone);
      expect(prefs.standingNotes, isEmpty);

      final fromList = AiPreferences.fromMap(const {
        'detailLevel': 'concise',
        'tone': 'Direct & Practical',
        'standingNotes': ['One', 'Two'],
      });
      expect(fromList.detailLevel, 'concise');
      expect(fromList.tone, 'Direct & Practical');
      expect(fromList.standingNotes, ['One', 'Two']);
    });
  });
}
