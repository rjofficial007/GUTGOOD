import 'package:flutter/material.dart';
import 'package:gutgood/core/constants/app_strings.dart';
import 'package:gutgood/core/models/models.dart';
import 'package:gutgood/core/theme/app_color_scheme.dart';
import 'package:gutgood/core/theme/app_palette.dart';

/// Concern level → UI color.
Color additiveConcernColor(BuildContext context, AdditiveConcernLevel level) {
  final scheme = context.appColorScheme;
  switch (level) {
    case AdditiveConcernLevel.low:
      return scheme.success;
    case AdditiveConcernLevel.moderate:
      return AppPalette.orange;
    case AdditiveConcernLevel.higher:
      return scheme.error;
    case AdditiveConcernLevel.unknown:
      return scheme.textMuted;
  }
}

enum IngredientImpactTone { positive, caution, negative, neutral }

/// Derives ingredient styling from the impact returned for the ingredient.
/// Supports both the explicit label used by current responses and descriptive
/// impact text saved by older scans.
IngredientImpactTone ingredientImpactTone(String impact) {
  final normalized = impact.trim().toLowerCase();
  if (normalized.isEmpty) return IngredientImpactTone.neutral;

  final label = RegExp(
    r'^(positive|negative|neutral|caution|moderate|warning)\b',
  ).firstMatch(normalized)?.group(1);
  switch (label) {
    case 'positive':
      return IngredientImpactTone.positive;
    case 'negative':
      return IngredientImpactTone.negative;
    case 'caution':
    case 'moderate':
    case 'warning':
      return IngredientImpactTone.caution;
    case 'neutral':
      return IngredientImpactTone.neutral;
  }

  if (RegExp(
    r'\b(trigger|irritat|high-glycemic|low fiber|ultra-processed|highly processed|excessive|harmful|concern)\b',
  ).hasMatch(normalized)) {
    return IngredientImpactTone.negative;
  }
  if (RegExp(
    r'\b(high|elevated)\s+(?:in\s+)?(?:sodium|salt|sugar|saturated fat|trans fat)\b|\b(added sugar|preservative|artificial|engineered additive)\b',
  ).hasMatch(normalized)) {
    return IngredientImpactTone.caution;
  }
  if (RegExp(
    r'\b(gut-friendly|probiotic|prebiotic|antioxidant|whole grain|fiber|healthy|supports|source of|nutrient-rich|beneficial|high[- ]quality protein|high protein|high fiber)\b',
  ).hasMatch(normalized)) {
    return IngredientImpactTone.positive;
  }
  return IngredientImpactTone.neutral;
}

Color ingredientImpactColor(BuildContext context, String impact) {
  final scheme = context.appColorScheme;
  switch (ingredientImpactTone(impact)) {
    case IngredientImpactTone.positive:
      return scheme.success;
    case IngredientImpactTone.negative:
      return scheme.error;
    case IngredientImpactTone.caution:
      return AppPalette.orange;
    case IngredientImpactTone.neutral:
      return scheme.textMuted;
  }
}

/// Split a free-text allergen summary ('Milk, Soy', 'Contains: gluten') into items.
List<String> parseAllergenItems(String? raw) {
  if (raw == null || raw.trim().isEmpty) return const [];
  final text = raw.trim().replaceAll(RegExp(r'^(contains|may contain)\s*:?\s*', caseSensitive: false), '');
  if (RegExp(r'^(none|no\s+allergens?|not\s+detected|n/?a)\b', caseSensitive: false).hasMatch(text)) return const [];
  var parts = text.split(RegExp(r'[,;•\n]')).map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
  if (parts.length == 1 && parts.first.contains(RegExp(r'\sand\s', caseSensitive: false))) {
    parts = parts.first.split(RegExp(r'\sand\s', caseSensitive: false)).map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
  }
  return parts;
}

/// Concern rank for sorting additives.
int additiveConcernRank(AdditiveConcernLevel level) {
  switch (level) {
    case AdditiveConcernLevel.higher:
      return 3;
    case AdditiveConcernLevel.moderate:
      return 2;
    case AdditiveConcernLevel.low:
      return 1;
    case AdditiveConcernLevel.unknown:
      return 0;
  }
}

/// Human label for how this scan was captured.
String scanSourceLabel(ScanResult scan) {
  if (scan.barcode != null && scan.barcode!.isNotEmpty) return AppStrings.barcodeSource;
  final s = (scan.source ?? '').toLowerCase();
  if (s.contains('menu')) return AppStrings.menuSource;
  if (s.contains('label')) return AppStrings.labelSource;
  return AppStrings.photoSource;
}
