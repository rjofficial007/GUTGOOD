import 'package:flutter_test/flutter_test.dart';
import 'package:gutgood/core/utils/image_utils.dart';

void main() {
  group('formatFoodSearchQuery', () {
    test('disambiguates brand and non-food name collisions', () {
      expect(formatFoodSearchQuery('apple'), 'apple fruit food photo');
      expect(formatFoodSearchQuery('apples'), 'apple fruit food photo');
      expect(formatFoodSearchQuery('kiwi'), 'kiwi fruit food photo');
      expect(formatFoodSearchQuery('kiwis'), 'kiwi fruit food photo');
      expect(formatFoodSearchQuery('orange'), 'orange fruit food photo');
      expect(formatFoodSearchQuery('oranges'), 'orange fruit food photo');
      expect(formatFoodSearchQuery('blackberry'), 'blackberry fruit food photo');
      expect(formatFoodSearchQuery('turkey'), 'cooked turkey meat food dish');
      expect(formatFoodSearchQuery('chicken'), 'cooked chicken food dish');
      expect(formatFoodSearchQuery('subway'), 'subway sandwich food');
      expect(formatFoodSearchQuery('target'), 'target food dish');
      expect(formatFoodSearchQuery('dates'), 'date fruit food');
    });

    test('appends food context descriptors when missing', () {
      expect(formatFoodSearchQuery('avocado'), 'avocado food dish photo');
      expect(formatFoodSearchQuery('salmon roll'), 'salmon roll food dish photo');
      expect(formatFoodSearchQuery('pancake'), 'pancake food dish photo');
    });

    test('preserves query if food descriptor is already present', () {
      expect(formatFoodSearchQuery('fruit salad'), 'fruit salad');
      expect(formatFoodSearchQuery('chicken soup'), 'chicken soup');
      expect(formatFoodSearchQuery('healthy food'), 'healthy food');
      expect(formatFoodSearchQuery('pasta dish'), 'pasta dish');
    });

    test('handles empty and null queries gracefully', () {
      expect(formatFoodSearchQuery(null), 'healthy food dish photo');
      expect(formatFoodSearchQuery(''), 'healthy food dish photo');
      expect(formatFoodSearchQuery('   '), 'healthy food dish photo');
    });
  });

  group('getFallbackDynamicImageUrl', () {
    test('generates Bing search URL with disambiguated food query', () {
      final appleUrl = getFallbackDynamicImageUrl('apple');
      expect(appleUrl, contains('q=apple%20fruit%20food%20photo'));

      final subwayUrl = getFallbackDynamicImageUrl('subway');
      expect(subwayUrl, contains('q=subway%20sandwich%20food'));
    });
  });
}
