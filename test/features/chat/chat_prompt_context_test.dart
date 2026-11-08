import 'package:flutter_test/flutter_test.dart';
import 'package:gutgood/core/models/chat/chat_message.dart';
import 'package:gutgood/core/models/journal/meal_log.dart';
import 'package:gutgood/core/models/scans/scan_result.dart';
import 'package:gutgood/core/models/scans/scan_result_details.dart';
import 'package:gutgood/features/chat/domain/services/chat_prompt_context.dart';

void main() {
  group('ChatPromptContext.isStatelessScanMode', () {
    test('recognizes product, label, and menu scans case-insensitively', () {
      expect(ChatPromptContext.isStatelessScanMode('PRODUCT_BARCODE'), isTrue);
      expect(
        ChatPromptContext.isStatelessScanMode('ingredients_label'),
        isTrue,
      );
      expect(ChatPromptContext.isStatelessScanMode('Restaurant_Menu'), isTrue);
    });

    test('prunes image modes while keeping ordinary chat contextual', () {
      expect(ChatPromptContext.isStatelessScanMode('FOOD'), isTrue);
      expect(ChatPromptContext.isStatelessScanMode('chat'), isFalse);
      expect(ChatPromptContext.isStatelessScanMode(null), isFalse);
    });
  });

  group('ChatPromptContext.buildLatestMealContext', () {
    test('returns null when messages list is empty', () {
      expect(ChatPromptContext.buildLatestMealContext([]), isNull);
    });

    test('does not treat a non-food scan as latest meal context', () {
      final messages = [
        ChatMessage(
          localId: 'non-food',
          role: 'ai',
          text: 'Here is some general guidance.',
          scanData: ScanResult(
            productName: 'Weight Management Support',
            brand: 'GutGood',
            score: 0,
            category: 'non-food',
            impactType: ImpactType.neutral,
            impact: 'Score unavailable',
            createdAt: DateTime.now(),
          ),
          foodMentions: const ['Weight Management Support'],
          createdAt: DateTime.now(),
        ),
      ];

      expect(ChatPromptContext.buildLatestMealContext(messages), isNull);
    });

    test(
      'returns null when no message contains scanData, mealLogs, or foodMentions',
      () {
        final messages = [
          ChatMessage(
            localId: '1',
            role: 'user',
            text: 'Hello',
            createdAt: DateTime.now(),
          ),
          ChatMessage(
            localId: '2',
            role: 'ai',
            text: 'Hi! How can I help?',
            createdAt: DateTime.now(),
          ),
        ];
        expect(ChatPromptContext.buildLatestMealContext(messages), isNull);
      },
    );

    test(
      'extracts latest meal context from scanData on the newest AI message',
      () {
        final messages = [
          ChatMessage(
            localId: '3',
            role: 'user',
            text: 'Rate my meal',
            createdAt: DateTime.now(),
          ),
          ChatMessage(
            localId: '2',
            role: 'ai',
            text: 'Here is your meal analysis',
            scanData: ScanResult(
              productName: 'Grilled Salmon Salad',
              score: 88,
              brand: 'GutGood',
              category: 'meal',
              impactType: ImpactType.positive,
              impact: 'Nutrient-dense meal rich in omega-3s and fiber.',
              ingredients: const [
                Ingredient(
                  name: 'Salmon',
                  impact: 'High protein',
                ),
                Ingredient(
                  name: 'Spinach',
                  impact: 'High fiber',
                ),
              ],
              createdAt: DateTime.now().subtract(const Duration(minutes: 1)),
            ),
            createdAt: DateTime.now().subtract(const Duration(minutes: 1)),
          ),
          ChatMessage(
            localId: '1',
            role: 'ai',
            text: 'Older scan',
            scanData: ScanResult(
              productName: 'Pepperoni Pizza',
              score: 45,
              brand: 'GutGood',
              impactType: ImpactType.negative,
              impact: 'Processed pizza high in sodium.',
              createdAt: DateTime.now().subtract(const Duration(hours: 1)),
            ),
            createdAt: DateTime.now().subtract(const Duration(hours: 1)),
          ),
        ];

        final context = ChatPromptContext.buildLatestMealContext(messages);
        expect(context, contains('Latest Meal/Scan: Grilled Salmon Salad'));
        expect(context, contains('GutGood Score: 88/100'));
        expect(context, contains('Brand: GutGood'));
        expect(context, contains('Category: meal'));
        expect(context, contains('Components: Salmon, Spinach'));
        expect(
          context,
          contains('Summary: Nutrient-dense meal rich in omega-3s and fiber.'),
        );
      },
    );

    test(
      'extracts latest meal context from mealLogs when scanData is absent',
      () {
        final messages = [
          ChatMessage(
            localId: '2',
            role: 'ai',
            text: 'Logged meal',
            mealLogs: [
              MealLog(
                firestoreId: 'm1',
                items: const ['Chicken Breast', 'Quinoa', 'Broccoli'],
                notes: 'Healthy chicken and quinoa bowl',
                createdAt: DateTime.now(),
              ),
            ],
            createdAt: DateTime.now(),
          ),
        ];

        final context = ChatPromptContext.buildLatestMealContext(messages);
        expect(
          context,
          contains('Latest Meal/Scan: Chicken Breast, Quinoa, Broccoli'),
        );
        expect(
          context,
          contains('Components: Chicken Breast, Quinoa, Broccoli'),
        );
        expect(context, contains('Summary: Healthy chicken and quinoa bowl'));
      },
    );

    test('ignores sending or failed messages', () {
      final messages = [
        ChatMessage(
          localId: '2',
          role: 'user',
          text: 'Rate my meal',
          isSending: true,
          createdAt: DateTime.now(),
        ),
        ChatMessage(
          localId: '1',
          role: 'ai',
          text: 'Analysis',
          scanData: ScanResult(
            productName: 'Avocado Toast',
            score: 75,
            brand: 'GutGood',
            impactType: ImpactType.positive,
            impact: 'Healthy avocado toast.',
            createdAt: DateTime.now(),
          ),
          createdAt: DateTime.now().subtract(const Duration(minutes: 2)),
        ),
      ];

      final context = ChatPromptContext.buildLatestMealContext(messages);
      expect(context, contains('Latest Meal/Scan: Avocado Toast'));
    });
  });
}
