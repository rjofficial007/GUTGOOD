import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:gutgood/core/ai/classification/ai_classifier_service.dart';
import 'package:gutgood/core/ai/client/ai_client.dart';
import 'package:gutgood/core/ai/prompts/prompt_catalog.dart';
import 'package:mocktail/mocktail.dart';

class MockAiService extends Mock implements AiClient {}

void main() {
  late MockAiService mockAiService;
  late AiClassifierService classifierService;

  setUp(() {
    mockAiService = MockAiService();
    classifierService = AiClassifierServiceImpl(aiService: mockAiService);
  });

  group('AiClassifierService', () {
    test('classifyImage returns correct result on success', () async {
      const jsonResponse = '{"image_mode": "FOOD", "intent": "MEAL_RATING", "confidence": 0.9, "reason": "Looks like a salad"}';

      when(
        () => mockAiService.generateContent(
          imageBytes: any(named: 'imageBytes'),
          systemInstruction: any(named: 'systemInstruction'),
          prompt: any(named: 'prompt'),
          usageType: 'system',
        ),
      ).thenAnswer((_) async => jsonResponse);

      final result = await classifierService.classifyImage(imageBytes: Uint8List(0));

      expect(result.imageMode, 'FOOD');
      expect(result.intent, 'MEAL_RATING');
      expect(result.confidence, 0.9);
    });

    test('AI text classification uses the app prompt for meal rating requests', () async {
      when(
        () => mockAiService.generateContent(
          imageBytes: any(named: 'imageBytes'),
          systemInstruction: Prompts.intentDetectionInstruction,
          prompt: any(named: 'prompt'),
          usageType: 'system',
          mode: 'json',
        ),
      ).thenAnswer((_) async => '{"intent":"MEAL_RATING"}');

      for (final phrase in ['So, thoughts on that lunch?', 'How is my lunch?']) {
        expect(await classifierService.classifyTextIntent(userText: phrase), 'MEAL_RATING');
      }
      verify(
        () => mockAiService.generateContent(
          systemInstruction: Prompts.intentDetectionInstruction,
          prompt: any(named: 'prompt'),
          usageType: 'system',
          mode: 'json',
        ),
      ).called(2);
    });

    test('text classification includes the latest message and recent context', () async {
      String? submittedPrompt;
      when(
        () => mockAiService.generateContent(
          imageBytes: any(named: 'imageBytes'),
          systemInstruction: Prompts.intentDetectionInstruction,
          prompt: any(named: 'prompt'),
          usageType: 'system',
          mode: 'json',
        ),
      ).thenAnswer((invocation) async {
        submittedPrompt = invocation.namedArguments[#prompt] as String;
        return '{"intent":"NUTRITION_ANALYSIS"}';
      });

      final result = await classifierService.classifyTextIntent(userText: 'How many calories are in this?');

      expect(result, 'NUTRITION_ANALYSIS');
      await classifierService.classifyTextIntent(
        userText: 'How much protein does that have?',
        historySummary: 'The user was asking about a chicken curry meal.',
      );
      expect(submittedPrompt, contains('The user was asking about a chicken curry meal.'));
      expect(submittedPrompt, contains('How much protein does that have?'));
    });

    test('invalid classifier output safely defaults to complete analysis', () async {
      when(
        () => mockAiService.generateContent(
          imageBytes: any(named: 'imageBytes'),
          systemInstruction: Prompts.intentDetectionInstruction,
          prompt: any(named: 'prompt'),
          usageType: 'system',
          mode: 'json',
        ),
      ).thenAnswer((_) async => '{"intent":"NOT_A_REAL_INTENT"}');

      final result = await classifierService.classifyTextIntent(userText: '  Is This Healthy?  ');

      expect(result, 'COMPLETE_ANALYSIS');
    });

    test('greetings can be classified as general chat by the model', () async {
      when(
        () => mockAiService.generateContent(
          imageBytes: any(named: 'imageBytes'),
          systemInstruction: Prompts.intentDetectionInstruction,
          prompt: any(named: 'prompt'),
          usageType: 'system',
          mode: 'json',
        ),
      ).thenAnswer((_) async => '{"intent":"GENERAL_CHAT"}');

      final result = await classifierService.classifyTextIntent(userText: 'Hello');

      expect(result, 'GENERAL_CHAT');
    });
  });

  group('classifyImage UI-hint fast path (K-3)', () {
    test('known hints resolve the mode with zero model calls', () async {
      const hints = {'food': 'FOOD', 'menu': 'RESTAURANT_MENU', 'label': 'INGREDIENTS_LABEL', 'barcode': 'PRODUCT_BARCODE'};
      for (final entry in hints.entries) {
        final result = await classifierService.classifyImage(imageBytes: Uint8List(0), modeHint: entry.key);

        expect(result.imageMode, entry.value);
        expect(result.intent, 'COMPLETE_ANALYSIS');
        expect(result.confidence, 1.0);
        expect(result.reason, 'ui-hint');
      }
      verifyZeroInteractions(mockAiService);
    });

    test('hinted intent resolves from text without vision bytes', () async {
      when(
        () => mockAiService.generateContent(
          imageBytes: any(named: 'imageBytes'),
          systemInstruction: Prompts.intentDetectionInstruction,
          prompt: any(named: 'prompt'),
          usageType: 'system',
          mode: 'json',
        ),
      ).thenAnswer((_) async => '{"intent":"NUTRITION_ANALYSIS"}');

      final result = await classifierService.classifyImage(imageBytes: Uint8List(0), userText: 'How many calories?', modeHint: 'food');

      expect(result.imageMode, 'FOOD');
      expect(result.intent, 'NUTRITION_ANALYSIS');
      verify(
        () => mockAiService.generateContent(
          systemInstruction: Prompts.intentDetectionInstruction,
          prompt: any(named: 'prompt'),
          usageType: 'system',
          mode: 'json',
        ),
      ).called(1);
    });

    test('hints are case and whitespace tolerant', () async {
      final result = await classifierService.classifyImage(imageBytes: Uint8List(0), modeHint: '  Menu ');

      expect(result.imageMode, 'RESTAURANT_MENU');
      verifyZeroInteractions(mockAiService);
    });

    test('gallery and unknown hints fall through to vision classification', () async {
      const jsonResponse = '{"image_mode": "PACKAGED_PRODUCT", "intent": "COMPLETE_ANALYSIS", "confidence": 0.8}';
      when(
        () => mockAiService.generateContent(
          imageBytes: any(named: 'imageBytes'),
          systemInstruction: any(named: 'systemInstruction'),
          prompt: any(named: 'prompt'),
          usageType: 'system',
        ),
      ).thenAnswer((_) async => jsonResponse);

      for (final hint in ['gallery', 'unknown', null]) {
        final result = await classifierService.classifyImage(imageBytes: Uint8List(0), modeHint: hint);

        expect(result.imageMode, 'PACKAGED_PRODUCT');
        expect(result.reason, isNull);
      }
      verify(
        () => mockAiService.generateContent(
          imageBytes: any(named: 'imageBytes'),
          systemInstruction: any(named: 'systemInstruction'),
          prompt: any(named: 'prompt'),
          usageType: 'system',
        ),
      ).called(3);
    });
  });
}
