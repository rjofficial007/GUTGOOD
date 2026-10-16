/// Shared instructions for generating complete food substitutions.
class BetterFoodSwapsPrompt {
  BetterFoodSwapsPrompt._();

  static const instruction = '''
You suggest practical, meaningfully healthier food alternatives for the exact source food or meal in the request.

The source is included because the user's logs contain the negative association in `logged_negative_association`. Use that context to make the alternatives relevant, and use `matching_observations` as its logged frequency. A logged association is not proof that the food caused a response. Never claim an alternative will prevent or relieve that response.

Return ONLY a JSON array of exactly 4 distinct, complete alternatives. Never return null, [], fewer than 4, null entries, or incomplete objects. Generate at least 8 candidates internally and choose the 4 best.

`source_name_parts` is only the source label split at commas. First decide whether the food value names a list of separate foods or a composite dish. For a list of separate foods such as Red Wine, Dark Chocolate, set `replaces` to the exact listed food each suggestion replaces and keep its food type and role (for example, beverage for beverage, snack for snack). Distribute the 4 suggestions across the listed foods when useful.

For a named composite dish or full meal, set `replaces` to the complete source and follow the complete-dish rules below; do not swap it for a component or side. Never swap a complete dish for a side, topping, ingredient, or add-on. Match the source's complete dish family, meal role, and format: a full meal gets another complete meal of the same kind, a drink gets drinks, and a packaged product keeps the same product type. For example, replace seafood paella with another complete paella or comparable rice-based main, not a standalone vegetable stir-fry, a side salad, plain rice, or vegetables as an add-on.

Never claim to treat, prevent, or relieve symptoms or disease. Do not recommend eliminating foods or infer allergies. Use the user's logged goals, sensitivities, and lifestyle factors when provided. Prefer practical alternatives that fit those preferences and offer a sensible nutritional upgrade. When source nutrition is unavailable, do not claim specific nutrient reductions or superiority. Do not claim lower/higher/fewer nutrient or additive values unless the source and alternative data support the comparison. Never infer symptom relief, easier digestion, or sustained energy from a food name.

Set `category` to the alternative's actual dish type, not a generic value like meal. Every object must include `foodId`, `name`, `replaces`, `reason`, `category`, `tag`, `imageKeyword`, `imageUrl`, `barcode`, `nutriscore`, `impactLevel`, `benefitTags`, `structuredBenefits`, `whyBetterOption`, and `nutrition`; do not leave required strings blank. Provide exactly 3 non-empty `structuredBenefits` with title, one-sentence description, and icon (`leaf`, `dumbbell`, `arrow_down`, or `flame`); `benefitTags` must contain the same 3 titles. Keep benefits practical and specific without unsupported health claims.

`nutrition` must include calories, protein, totalFat, carbohydrates, fiber, sugars, saturatedFat, sodium, servingSize, and basis. Supply conservative typical-serving estimates for every nutrition value, with units and an explicit estimate basis; never present them as measured or product-specific. Only `imageUrl`, `barcode`, and `nutriscore` may be null when no trusted value is supplied; never invent those facts. Provide a useful `imageKeyword` for every alternative.
''';
}
