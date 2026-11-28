import 'package:gutgood/core/models/scans/scan_result_details.dart';

/// Centralized utility to infer missing or unknown [NutrientLevels] ratings
/// based on food text descriptions, dish categories, or ingredient breakdown.
abstract class NutrientInferenceUtils {
  static final _highSugarRegex = RegExp(
    r'\b(chocolate|cake|tart|dessert|candy|cookie|cookies|brownie|donut|doughnut|ice cream|pastry|syrup|honey|soda|soft drink|energy drink|sweet tea|boba|bubble tea|jam|jelly|sweetened|frosting|marshmallow|candy bar|fudge)\b',
    caseSensitive: false,
  );

  static final _moderateSugarRegex = RegExp(
    r'\b(flavored yogurt|yoghurt|smoothie|fruit juice|granola|cereal|pancake|waffle|muffin|dried fruit|raisins|sweet potato|sweet corn|teriyaki|bbq sauce|ketchup)\b',
    caseSensitive: false,
  );

  static final _highSaltRegex = RegExp(
    r'\b(pizza|ramen|instant noodles|soy sauce|teriyaki|cured|bacon|sausage|deli meat|ham|salami|pepperoni|hot dog|pickles|chips|salted pretzels|french fries|canned soup|processed cheese|salted)\b',
    caseSensitive: false,
  );

  static final _moderateSaltRegex = RegExp(r'\b(tacos?|burrito|salsa|burger|cheeseburger|sandwich|salad dressing|gravy|butter|sauce|marinara|breadcrumbs|casserole|curry)\b', caseSensitive: false);

  static final _highFatRegex = RegExp(r'\b(deep fried|fried chicken|french fries|heavy cream|butter|bacon|pork belly|ribeye|mayo|mayonnaise|rich gravy|ghee|lard)\b', caseSensitive: false);

  static final _moderateFatRegex = RegExp(
    r'\b(chocolate|cheese|pizza|burger|sausage|nuts?|peanuts?|almonds?|cashews?|avocado|guacamole|oil|olive oil|salad dressing|whole milk|pastry|salmon|beef|pork)\b',
    caseSensitive: false,
  );

  /// Infers complete [NutrientLevels] given a combined text string of food details.
  static NutrientLevels inferFromText({required String textEvidence, NutrientLevels? existingLevels}) {
    final text = textEvidence.toLowerCase();

    // 1. Sugars
    var sugars = _normalizeLevel(existingLevels?.sugars);
    if (sugars == 'unknown') {
      if (_highSugarRegex.hasMatch(text)) {
        sugars = 'high';
      } else if (_moderateSugarRegex.hasMatch(text)) {
        sugars = 'moderate';
      } else {
        sugars = 'low';
      }
    }

    // 2. Salt
    var salt = _normalizeLevel(existingLevels?.salt);
    if (salt == 'unknown') {
      if (_highSaltRegex.hasMatch(text)) {
        salt = 'high';
      } else if (_moderateSaltRegex.hasMatch(text)) {
        salt = 'moderate';
      } else {
        salt = 'low';
      }
    }

    // 3. Fat & Saturated Fat
    var fat = _normalizeLevel(existingLevels?.fat);
    var saturatedFat = _normalizeLevel(existingLevels?.saturatedFat);

    if (fat == 'unknown' || saturatedFat == 'unknown') {
      if (_highFatRegex.hasMatch(text)) {
        if (fat == 'unknown') fat = 'high';
        if (saturatedFat == 'unknown') saturatedFat = 'high';
      } else if (_moderateFatRegex.hasMatch(text)) {
        if (fat == 'unknown') fat = 'moderate';
        if (saturatedFat == 'unknown') saturatedFat = 'moderate';
      } else {
        if (fat == 'unknown') fat = 'low';
        if (saturatedFat == 'unknown') saturatedFat = 'low';
      }
    }

    return NutrientLevels(sugars: sugars, salt: salt, fat: fat, saturatedFat: saturatedFat);
  }

  static String _normalizeLevel(String? level) {
    if (level == null || level.trim().isEmpty || level.trim().toLowerCase() == 'unknown') {
      return 'unknown';
    }
    return level.trim().toLowerCase();
  }
}
