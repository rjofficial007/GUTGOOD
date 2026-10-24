import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:gutgood/core/ai/classification/ai_classifier_service.dart';

void main() {
  late AiClassifierService classifierService;

  setUp(() {
    classifierService = AiClassifierServiceImpl();
  });

  group('single-pass intent classification', () {
    test(
      'uses a local rule for clear text intent without a model request',
      () async {
        expect(
          await classifierService.classifyTextIntent(
            userText: 'How many calories are in this?',
          ),
          'NUTRITION_ANALYSIS',
        );
        expect(
          await classifierService.classifyTextIntent(userText: 'Hello'),
          'GENERAL_CHAT',
        );
      },
    );

    test(
      'routes ambiguous text to complete analysis without a classifier request',
      () async {
        expect(
          await classifierService.classifyTextIntent(
            userText: 'How is my lunch?',
            historySummary: 'The user was asking about chicken curry.',
          ),
          'COMPLETE_ANALYSIS',
        );
      },
    );

    test(
      'known image hints resolve locally and preserve clear text intent',
      () async {
        const hints = {
          'food': 'FOOD',
          'menu': 'RESTAURANT_MENU',
          'label': 'INGREDIENTS_LABEL',
          'barcode': 'PRODUCT_BARCODE',
        };
        for (final entry in hints.entries) {
          final result = await classifierService.classifyImage(
            imageBytes: Uint8List(0),
            userText: entry.key == 'menu'
                ? 'What should I order here?'
                : 'Is this healthy?',
            modeHint: entry.key,
          );
          expect(result.imageMode, entry.value);
          expect(result.confidence, 1.0);
        }
      },
    );

    test('gallery images are analyzed in the main vision response', () async {
      final result = await classifierService.classifyImage(
        imageBytes: Uint8List.fromList([1, 2, 3]),
        modeHint: 'gallery',
      );

      expect(result.imageMode, 'UNKNOWN');
      expect(result.intent, 'GENERAL_IMAGE_ANALYSIS');
      expect(result.reason, 'single-pass-vision');
    });

    test(
      'ambiguous image text uses complete analysis in the main vision request',
      () async {
        final result = await classifierService.classifyImage(
          imageBytes: Uint8List.fromList([1, 2, 3]),
          userText: 'So, thoughts on that lunch?',
          modeHint: 'gallery',
        );

        expect(result.imageMode, 'UNKNOWN');
        expect(result.intent, 'COMPLETE_ANALYSIS');
        expect(result.confidence, 0.5);
      },
    );
  });
}
