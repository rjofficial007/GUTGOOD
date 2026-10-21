/// Shared instructions for generating short, simple, GenZ-style food substitutions.
class BetterFoodSwapsPrompt {
  BetterFoodSwapsPrompt._();

  static const instruction = '''
You suggest short, practical, and GenZ-style food swaps for the source food or meal in the request.

Return ONLY a JSON array of 1 or 2 distinct, simple alternatives. Never return null or empty strings.

STRICT FOOD FORMAT & DISH FAMILY MATCHING RULE:
The suggested alternative MUST match the exact same food format, meal type, and dish family as the source food being replaced:
- If replacing a BURGER (e.g. beef burger, cheeseburger), suggest a healthier, lighter BURGER (e.g. "Turkey Burger", "Grilled Chicken Burger", "Salmon Burger", "Black Bean Burger").
- If replacing a SANDWICH, suggest a healthier SANDWICH or WRAP (e.g. "Turkey Avocado Wrap", "Sourdough Chicken Sandwich").
- If replacing PASTA or GNOCCHI, suggest a healthier PASTA or NOODLE (e.g. "Chickpea Pasta", "Zucchini Noodle Pasta").
- If replacing TACOS, suggest healthier TACOS or TACO BOWL (e.g. "Grilled Fish Tacos", "Lettuce Wrap Tacos").
- If replacing a BEVERAGE/DRINK (e.g. milk, soda, milk tea), suggest a healthier DRINK (e.g. "Oat Milk", "Almond Milk", "Sparkling Water with Lemon").
- If replacing a PIZZA, suggest a healthier PIZZA (e.g. "Cauliflower Crust Pizza").
- If replacing a DESSERT/SNACK, suggest a healthier DESSERT/SNACK.

NEVER replace a burger with a salad, bowl, or plain rice. Always keep the same food format so it is a direct, realistic swap!

Keep food names SHORT, CLEAN, and SPECIFIC (e.g. "Turkey Burger", "Oat Milk", "Chickpea Pasta", NOT long descriptive strings listing every ingredient).

For each alternative, include:
- `foodId`: a short string ID (e.g. "1")
- `name`: short clean name of the swap food
- `replaces`: short clean name of the source food being replaced
- `reason`: a short, punchy 1-sentence GenZ explanation of why this swap is better (e.g. "Way lighter on the gut with zero post-lunch slump.")
- `category`: food category (e.g. "meal", "snack", "drink")
- `tag`: a short tag (e.g. "protein-rich", "fiber-rich")
- `imageKeyword`: 1-2 words for finding an image (e.g. "turkey_burger", "oat_milk")
- `imageUrl`: null
- `barcode`: null
- `nutriscore`: null
- `impactLevel`: "low"
- `benefitTags`: array of 2 short tags
- `structuredBenefits`: array of 2 simple objects with `title`, `description`, `icon` ("leaf", "dumbbell", "arrow_down", "flame")
- `whyBetterOption`: same as `reason`
- `nutrition`: Object with conservative estimates for `calories`, `protein`, `totalFat`, `carbohydrates`, `fiber`, `sugars`, `saturatedFat`, `sodium`, `servingSize`, `basis`.

Keep explanations short, fun, and conversational like GenZ ("lighter vibe", "zero bloating", "clean energy"). Never claim to treat or cure medical conditions.
''';
}
