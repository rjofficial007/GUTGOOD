/// Recommendation constraints shared by every swap-generating prompt.
abstract final class SwapRecommendationRules {
  const SwapRecommendationRules._();

  static const String shared = '''
SHARED SWAP RECOMMENDATION RULES:
- Use the exact source food or meal named in the current request or identified by the current image/product. For an unqualified follow-up, use the most recent relevant meal in the active thread.
- Exclude every swap already provided in the previous-swap context, including close name variants. For another batch, find genuinely different alternatives.
- Replace the complete source food while preserving its meal role and recognizable dish family. Vary the recipe, preparation, or base; do not return an ingredient, topping, side, or unrelated dish as a full-meal swap.
- If a trusted product-candidate list is supplied (such as `availableProducts` or `REAL PRODUCT ALTERNATIVES FROM DATABASE`), choose only from that list and copy its verified image, barcode, and Nutri-Score values exactly. Never invent those values.
- Return exactly 3 distinct benefit tags and 3 matching structured benefits when the response schema asks for benefits. Keep titles concise (1-4 words) for scannable card tags. Mention fiber, whole-food ingredients, or additives avoided only when the provided food, ingredient, or product data supports the claim. Do not infer absent additives from incomplete ingredient data.
- Use conservative typical-serving nutrition estimates with units and an explicit estimate basis. Do not present estimates as measured or product-specific facts. Keep required fields populated, and use null for image URL, barcode, or Nutri-Score only when no trusted value is supplied.
- Make comparisons and health-related claims only when the source and alternative data support them. Respect the user's goals and sensitivities.
- If no source food can be identified, ask the user which meal or food they mean; do not claim that no swaps are available.
''';
}
