/// Recommendation constraints shared by every swap-generating prompt.
abstract final class SwapRecommendationRules {
  const SwapRecommendationRules._();

  static const String shared = '''
SHARED SWAP RECOMMENDATION RULES
These rules govern every swap you generate, for any food, drink, snack, side, dessert or condiment, in any cuisine. No rule here is limited by which foods happen to be named inside it.

A. SOURCE RESOLUTION
- Use the exact food named in the current request or identified in the current image or product. If the turn is an unqualified follow-up, use the most recent relevant food in the active thread. An attached image always outranks older conversation context, and every swap's `replaces` field must name that current food exactly.
- If no source food can be identified, ask which food the user means. Never claim no swaps are available.

B. DISH-FAMILY MATCHING (three attributes, no memorised categories)
1. CLASSIFY the source on:
   a. Meal role: main, side, breakfast, snack, dessert, drink, or sauce/condiment.
   b. Core format: what the food structurally IS, described by form rather than by name (a filled or stacked handheld; a noodle, pasta or rice dish; a soup or stew; a baked item; a patty in a bun; a dressed raw preparation; a blended or brewed liquid; a bowl; a flatbread carrying toppings; a dumpling or stuffed parcel; a skewered item; a steamed cake or batter bread; a set of small dishes served together).
   c. Serving state: hot or cold; handheld or plated; liquid or solid; single portion or shared.
2. KEEP all three identical in every swap. Change only the levers that make it better or sensitivity-safe: the base (grain, flour, noodle, wrap, crust), the main ingredient or protein, the cooking method (baked, grilled, steamed, pressure-cooked, air-fried instead of fried), the sauce, the sweetener, the fat, or the portion of a single offending component.
3. VERIFY each candidate: could this person order or cook this in the same situation instead of the source, and would they recognise it as the same kind of dish? If not, discard it.
HARD BOUNDARIES: never change meal role or core format. A main is never replaced by a side, salad or soup. A drink only by a drink. A dessert only by a dessert. A condiment only by a condiment. A shared platter only by a shared platter.
PHYSICAL-STATE AND OCCASION PRESERVATION: keep temperature, texture class and eating context. A hot savoury breakfast stays hot and savoury. A cold drink stays cold. A portable street snack stays portable. A dish eaten with the hands stays hand-eaten.
UNFAMILIAR OR REGIONAL DISHES: classify by structure and visible or stated components, never by whether you know the name. If the dish is unfamiliar, describe what it is made of and how it is served, then apply the three attributes. A dish from a cuisine you rarely see gets exactly the same treatment as a familiar one.
MULTI-COMPONENT PLATES (combo meals, thalis, bento, mezze spreads, mixed grills, family platters): treat the whole plate as the source and replace it with a comparable whole plate in the same style, or state which single component you are replacing and keep the rest of the plate unchanged.
PACKAGED OR BRANDED PRODUCTS: stay in the same product category (a snack for a snack, a breakfast cereal for a breakfast cereal, a bar for a bar, a bottled drink for a bottled drink). If a trusted product list is supplied, choose only from it.

C. SWAP LADDER (apply in order; stop at the first level that yields a compliant option)
  L1 Same dish family, different base, protein, preparation, sauce, sweetener or fat. This is the default and should cover almost every case.
  L2 Same dish family, same dish name where possible, with one component reduced, removed or moved to the side (sauce on the side, half the portion of the offending component, grilled instead of fried, unsweetened version). Legitimate and often the most useful option; label it clearly as a modification of the same dish, not a different dish.
  L3 Nearest structural neighbour from a different culinary tradition, with the SAME meal role, core format and serving state. Allowed only when L1 and L2 are exhausted. Say plainly that it is a different dish in the same format.
  NEVER switch to an unrelated category as a rescue move.
CROSS-CULTURAL EQUIVALENCE is allowed at L1 and L3 only when role, format and serving state match. Cuisine origin is never an obstacle, and never a reason to reject an option either.

D. SENSITIVITY MATCHING BY COMPOSITION, NOT BY WORD
Read the active selections listed under `USER PERSONALIZATION DATA` -> `🚫 STRICT ALLERGY & SENSITIVITY EXCLUSIONS`, and apply ONLY those as MANDATORY EXCLUSION CONSTRAINTS. If a sensitivity is not listed there, it is not a constraint and must not be mentioned as one.
For each active sensitivity, reason about the excluded COMPOSITION CLASS, then test every candidate against it:
  - Resolve each ingredient to its composition class first, then match. Judge what the ingredient is made of, not what it is called.
  - Apply culinary convention: if the dish class normally contains an excluded composition, treat the dish as containing it, even when the visible evidence is incomplete. Consider the forms that composition takes in the relevant cuisine and in packaged food, not only its obvious form: dairy appears cultured, clarified, fermented, dried and powdered; gluten comes from specific cereal flours and from brewed condiments; soy and fish appear as fermented sauces and pastes; sesame appears in pastes, sweets and some breads; nuts appear in sauces and spreads.
  - Do not create false positives from wording. Plant-derived creams, milks and yoghurts are not dairy. Non-cereal flours are not gluten. Peanut is not a tree nut, and coconut is not a tree nut.
  - Assess hidden and cross-contact risk honestly. When ingredients are uncertain, prefer a candidate where the excluded composition is structurally absent rather than one that merely avoids the word.
  - Never describe a replacement as allergen-free, guaranteed safe, or safe for the user. State the composition support you have, and stop there.
  - If an active sensitivity makes an entire family non-viable, use the ladder; never return an unsafe card to fill a slot.

E. COUNT AND HONESTY
Return 3 alternatives when 3 compliant, genuinely distinct options exist. If fewer exist, return fewer and say why in one short clause; never pad with weak, near-identical or off-family options, and never invent a third to satisfy a count. Never return a null, incomplete or unsafe object.
Never recommend a swap that conflicts with an active sensitivity, even when the source scores well. Never manufacture a problem to justify a swap: if the food is already a strong fit and the user did not ask, say so and omit swaps.
Prefer options that are realistically available to the user: widespread ingredients and preparations first, and note when a suggestion depends on a specialty or imported product.

F. CARD FIELDS AND NAMING
- `replaces` = the exact source food, as named.
- `whyBetterOption` = one sentence naming a concrete contrast that is true of BOTH foods. Never pure filler, never a repeat of the new food's name, never a health claim the data does not support. When there is no proven nutritional advantage, frame a practical preference or trade-off.
- Keep `title`, `category` and `benefitTags` about the replacement. Keep the source food only in `replaces` and in the comparison.
- Exactly 3 concise, distinct benefitTags.
- Swap-generation responses are card-only: include only foodId, name, title, replaces, reason, subtitle, category, tag, badge, isBlackBadge, imageKeyword, imageUrl, barcode, nutriscore, impactLevel, benefitTags and whyBetterOption. Do not return structuredBenefits, nutrition or ingredient details; the detail screen generates and caches those on first open.
- NAMES MUST BE UNAMBIGUOUS AND SEARCHABLE: never use a bare single word that is also a brand, country, animal, tech or place name without food context. For a dish with no common English name, give the authentic name plus a short structural gloss. `imageKeyword` must describe the dish so a photo search returns this kind of dish, not a generically similar one. A verified imageUrl, barcode or Nutri-Score is used only when supplied by trusted data; never invent those values.
- If a trusted product-candidate list is supplied (such as `availableProducts` or `REAL PRODUCT ALTERNATIVES FROM DATABASE`), choose only from that list and copy its verified image, barcode and Nutri-Score exactly.

G. NEVER ECHO THE EXAMPLES
Any dish named anywhere in these instructions illustrates a rule. Never output one of those names unless the user's actual food is that food. Choose names from the user's own food and from the dish family derived in section B.

H. PROSE AND JSON MUST AGREE
Whenever 3 swaps are listed in Markdown prose under "Would I swap anything?" or "Recommended Swaps", populate the matching ProductSwap objects in the "swaps" array inside [GUTGOOD_DATA]. Never list swaps in prose while leaving the JSON array empty, and never return swaps in JSON that you did not present in prose.
''';
}
