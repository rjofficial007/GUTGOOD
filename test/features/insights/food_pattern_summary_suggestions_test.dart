import 'package:flutter_test/flutter_test.dart';
import 'package:gutgood/core/models/models.dart';
import 'package:gutgood/features/insights/domain/models/food_pattern_summary.dart';

void main() {
  final now = DateTime(2026, 5, 1);

  group('FoodPatternSummary suggestions rotation and fallback visibility', () {
    test('returns up to 3 valid suggestions when summary is ready', () {
      final meals = [
        MealLog(id: 1, items: const ['Rice'], createdAt: now),
        MealLog(id: 2, items: const ['Pasta'], createdAt: now),
        MealLog(id: 3, items: const ['Soup'], createdAt: now),
      ];

      final summary = FoodPatternSummary.fromLogs(meals: meals, scans: const [], now: now);
      expect(summary.isReady, isTrue);

      final suggestions = summary.suggestions(shuffle: false);
      expect(suggestions, hasLength(3));
    });

    test('shuffling generates valid rotated suggestions across calls', () {
      final meals = [
        MealLog(id: 1, items: const ['Rice'], createdAt: now),
        MealLog(id: 2, items: const ['Pasta'], createdAt: now),
        MealLog(id: 3, items: const ['Soup'], createdAt: now),
      ];

      final summary = FoodPatternSummary.fromLogs(meals: meals, scans: const [], now: now);

      final set1 = summary.suggestions(shuffle: true).map((e) => e.name).toSet();
      final set2 = summary.suggestions(shuffle: true).map((e) => e.name).toSet();

      expect(set1, hasLength(3));
      expect(set2, hasLength(3));
    });

    test('returns safe fallback suggestions even when all primary candidates are logged', () {
      final allCandidates = [
        'Lentils',
        'Eggs',
        'Tofu',
        'Chicken',
        'Plain yogurt',
        'Salmon',
        'Edamame',
        'Chickpeas',
        'Turkey',
        'Cottage cheese',
        'Tempeh',
        'Quinoa',
        'Berries',
        'Chia seeds',
        'Broccoli',
        'Black beans',
        'Oatmeal',
        'Avocado',
        'Sweet potatoes',
        'Flaxseeds',
        'Spinach',
        'Asparagus',
        'Apples',
        'Pears',
      ];

      final meals = [
        MealLog(id: 1, items: allCandidates.sublist(0, 8), createdAt: now),
        MealLog(id: 2, items: allCandidates.sublist(8, 16), createdAt: now),
        MealLog(id: 3, items: allCandidates.sublist(16, 24), createdAt: now),
      ];

      final summary = FoodPatternSummary.fromLogs(meals: meals, scans: const [], now: now);
      final suggestions = summary.suggestions();

      expect(suggestions, hasLength(3));
    });

    test('strictly respects sensitivities in fallback mode', () {
      final allCandidates = [
        'Lentils',
        'Eggs',
        'Tofu',
        'Chicken',
        'Plain yogurt',
        'Salmon',
        'Edamame',
        'Chickpeas',
        'Turkey',
        'Cottage cheese',
        'Tempeh',
        'Quinoa',
        'Berries',
        'Chia seeds',
        'Broccoli',
        'Black beans',
        'Oatmeal',
        'Avocado',
        'Sweet potatoes',
        'Flaxseeds',
        'Spinach',
        'Asparagus',
        'Apples',
        'Pears',
      ];

      final meals = [
        MealLog(id: 1, items: allCandidates.sublist(0, 8), createdAt: now),
        MealLog(id: 2, items: allCandidates.sublist(8, 16), createdAt: now),
        MealLog(id: 3, items: allCandidates.sublist(16, 24), createdAt: now),
      ];

      final summary = FoodPatternSummary.fromLogs(meals: meals, scans: const [], now: now);
      final suggestions = summary.suggestions(sensitivities: const ['dairy', 'eggs']);

      expect(suggestions, hasLength(3));
      for (final suggestion in suggestions) {
        expect(suggestion.name.toLowerCase().contains('yogurt'), isFalse);
        expect(suggestion.name.toLowerCase().contains('cheese'), isFalse);
        expect(suggestion.name.toLowerCase().contains('egg'), isFalse);
      }
    });
  });
}
