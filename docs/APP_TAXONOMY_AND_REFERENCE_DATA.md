# 📋 GutGood — App Taxonomy & Reference Data Guide

> **Current Source Alignment:** November 2026  
> **Document Purpose:** Comprehensive reference catalog of all Health Goals, Sensitivities & Allergies, Lifestyle Traits, Cataloged Symptoms & Body Signals, Additive Concerns (E-Numbers), Cycle Sync Phases, and GutGood Score Generation Logic & Requirements configured across the GutGood application.

---

## 🎯 1. Health Goals (`AppConfigData.goalOptions`)

Predefined health goals that users can select during onboarding or update in **Profile → Personalization → Goals**. Used to personalize AI chat guidance, scan recommendations, and food swap suggestions.

| Goal Label | Icon Token | Description & AI Personalization Guidance |
|---|---|---|
| **Better energy** | `zap` | Focus on steady blood sugar, complex carbs, and B-vitamins; avoid crash-inducing UPFs. |
| **Less bloating** | `wind` | Identify gas-producing triggers, low-FODMAP guidance, and gut-soothing ingredients. |
| **Cleaner eating** | `salad` | Prioritize NOVA 1/2 whole foods, minimize artificial additives and UPF (NOVA 4) foods. |
| **Better skin** | `sparkles` | Highlight anti-inflammatory omega-3s, antioxidants, and low-glycemic/low-dairy choices. |
| **Gym performance** | `dumbbell` | Emphasize lean protein, muscle recovery nutrients, and sustained energy balance. |
| **Control cravings** | `cookie` | Support satiating fiber/protein pairings to prevent rapid glucose spikes and sugar crashes. |
| **Better mood** | `smile` | Support gut-brain axis with fermented foods, tryptophan, and microbiome diversity. |
| **Gut health** | `activity` | Maximize plant fiber diversity, prebiotics, and intestinal lining barrier support. |
| **Hormone balance** | `flower` | Micronutrient density and fiber support for healthy estrogen/progesterone metabolism. |
| **Weight balance** | `scale` | Balanced macronutrients, fiber-rich whole foods, and healthy metabolic support. |

---

## 🚫 2. Food Sensitivities & Allergies (`AppConfigData.sensitivityOptions`)

User-selected exclusions and sensitivities managed in **Profile → Personalization → Sensitivities & Allergies**. Passed into AI Vision, Barcode, Chat, and Swap prompts as strict constraints.

| Sensitivity / Allergy Label | Icon Token | Target Ingredients & Allergen Matching Patterns |
|---|---|---|
| **Dairy** | `milk` | Milk, cheese, yogurt, butter, cream, whey, casein, ghee, custard, lactose. |
| **Gluten** | `wheat` | Wheat flour, barley, rye, seitan, semolina, spelt, farro, bulgur, malt extract, gluten. |
| **Sugar** | `candy` | Added sugar, high-fructose corn syrup, refined cane sugar, sugary syrups, candy. |
| **Seed oils** | `droplet` | Canola oil, sunflower oil, sesame oil, soybean oil, vegetable oil, corn oil, cottonseed oil. |
| **Artificial dyes** | `palette` | Red 40, Yellow 5, Yellow 6, Blue 1, synthetic food colorings. |
| **Fast food** | `beef` | Ultra-processed fast food, deep-fried fast-food items, drive-thru meals. |
| **Spicy foods** | `flame` | Chili, hot sauce, cayenne pepper, jalapeño, habanero, sriracha, spicy peppers. |
| **Peanuts** | `nut` | Peanuts, groundnuts, peanut butter, peanut oil. |
| **Tree Nuts** | `nut` | Almonds, walnuts, cashews, pistachios, hazelnuts, pecans, macadamias, pine nuts. |
| **Shellfish** | `fish` | Shrimp, prawns, crab, lobster, mussels, oysters, scallops. |
| **Eggs** | `egg` | Whole eggs, egg yolks, egg whites, mayonnaise, mayo, meringue. |
| **Soy** | `leaf` | Soybeans, soya, tofu, edamame, tempeh, soy sauce, soy lecithin. |
| **Fish** | `fish` | Salmon, tuna, cod, anchovies, sardines, trout, mackerel. |
| **Sesame** | `wheat` | Sesame seeds, tahini, sesame oil. |
| **Not sure yet** | `helpCircle` | Exploration mode; AI applies standard gut-health screening. |

---

## 🏃 3. Lifestyle Traits & Factors (`AppConfigData.lifestyleOptions`)

User-selected contextual traits managed in **Profile → Personalization → Lifestyle**. Used as contextual background in AI prompts (not treated as strict exclusion rules).

| Lifestyle Option | Icon Token | Contextual AI Guidance |
|---|---|---|
| **Low energy** | `batteryLow` | Contextual awareness for energy slump periods; suggests gentle, hydrating options. |
| **Stressed lately** | `brain` | Contextual awareness for stress-induced gut sensitivity and digestive slowdown. |
| **Bloated often** | `wind` | Prioritizes easily digestible, low-fermentation foods and soothing teas. |
| **Late-night cravings** | `cookie` | Suggests night-friendly, low-glycemic, gut-soothing evening snacks. |
| **Trying to eat cleaner** | `leaf` | Encourages whole food swaps and clean label awareness. |
| **Healing my gut** | `heartPulse` | Focuses on soothing prebiotic foods, bone broths, and gut barrier support. |
| **Gym focused** | `dumbbell` | Takes pre/post-workout nutrition and protein needs into account. |
| **Just curious** | `search` | Informational tone focusing on educational gut insights. |

---

## 🩺 4. Cataloged Symptoms & Body Signals (`ExplicitSymptomReportDetector`)

Explicitly recognized symptoms cataloged in `ExplicitSymptomReportDetector`. When a user directly reports a symptom in Chat or Scanner, it is extracted, categorized by family, and persisted in `user_profiles/{uid}/journal_logs`.

| Symptom Display Name | Family Key | Recognized User Aliases & Phrases |
|---|---|---|
| **Energetic** | `energy-high` | energetic, energized, high energy, focused |
| **Fatigue** | `energy-low` | fatigue, tired, exhausted, sleepy, drowsy, groggy, low energy, poor energy, no energy, energy drop, sluggish, brain fog, drained, feeling drained |
| **Brain Fog** | `brain-fog` | brain fog, foggy head, mental fog, cloudy head, difficulty concentrating, trouble concentrating |
| **Bloating** | `bloating` | bloat, bloated, bloating |
| **Headache** | `headache` | headache, headaches, head pain, my head is pounding, head is pounding, head pounding, my head hurts |
| **Migraine** | `migraine` | migraine, migraines |
| **Ear Pain** | `ear-pain` | earache, ear pain, my ear hurts, my ear aches |
| **Tooth Pain** | `tooth-pain` | toothache, tooth pain, dental pain, my tooth hurts |
| **Dizziness** | `dizziness` | dizzy, dizziness, lightheaded, light headed, vertigo, room spinning |
| **Weakness** | `weakness` | weak, weakness, muscle weakness |
| **Numbness** | `numbness` | numb, numbness |
| **Tingling** | `tingling` | tingling, pins and needles |
| **Muscle Pain** | `muscle-pain` | muscle pain, muscle ache, muscle aches, my muscles hurt, my muscles ache, my muscles feel sore, sore muscles, muscle soreness, body ache, body aches |
| **Joint Pain** | `joint-pain` | joint pain, joint ache, joint aches, sore joints, my joints hurt, my joints ache, my joints feel sore |
| **Back Pain** | `back-pain` | back pain, backache, lower back pain, my back hurts, my back aches, my back is sore |
| **Neck Pain** | `neck-pain` | neck pain, stiff neck, my neck hurts, my neck aches, my neck is stiff, my neck feels stiff |
| **Gas** | `gas` | gas, gassy, flatulence |
| **Nausea** | `nausea` | nausea, nauseous, queasy, sick to my stomach, feel like throwing up |
| **Vomiting** | `vomiting` | vomit, vomiting, throwing up, threw up, puking |
| **Belching** | `belching` | burping, belching, burps |
| **Cramps** | `cramps` | cramp, cramps, cramping, abdominal cramps, period cramps, menstrual cramps |
| **Heartburn** | `heartburn` | heartburn, acid reflux, reflux |
| **Indigestion** | `indigestion` | indigestion, upset stomach |
| **Constipation** | `constipation` | constipation, constipated |
| **Diarrhea** | `diarrhea` | diarrhea, diarrhoea, loose stools, watery stool, watery stools, loose bowel movements |
| **Abdominal Pain** | `abdominal-pain` | stomach pain, stomach ache, stomachache, abdominal pain, belly pain, my stomach hurts, my stomach aches, my stomach feels upset, my belly hurts, my abdomen hurts |
| **Appetite Loss** | `appetite-loss` | loss of appetite, no appetite, reduced appetite, lack of appetite |
| **Thirst** | `thirst` | thirsty, excessive thirst |
| **Dry Mouth** | `dry-mouth` | dry mouth, mouth feels dry |
| **Swelling** | `swelling` | swelling, swollen, water retention |
| **Fever** | `fever` | fever, feverish, high temperature |
| **Chills** | `chills` | chills, shivering |
| **Cough** | `cough` | cough, coughing |
| **Sore Throat** | `sore-throat` | sore throat, throat pain, my throat hurts, my throat is sore |
| **Nasal Congestion** | `nasal-congestion` | congestion, nasal congestion, stuffy nose, blocked nose, my nose is stuffy |
| **Sinus Pressure** | `sinus-pressure` | sinus pressure, sinus pain, sinus headache |
| **Sneezing** | `sneezing` | sneezing, sneeze, sneezes |
| **Runny Nose** | `runny-nose` | runny nose, my nose is running |
| **Shortness of Breath** | `shortness-of-breath` | shortness of breath, short of breath, breathless, trouble breathing, difficulty breathing, can't catch my breath |
| **Chest Pain** | `chest-pain` | chest pain, chest tightness, my chest hurts, my chest feels tight |
| **Palpitations** | `palpitations` | palpitations, heart racing, racing heart, heart pounding, my heart is racing |
| **Rash** | `rash` | rash, skin rash, hives, skin irritation |
| **Itching** | `itching` | itchy, itching, itchiness, my skin is itchy |
| **Eye Strain** | `eye-strain` | eye strain, eyes are strained, my eyes hurt, my eyes feel strained, eye pain |
| **Eye Irritation** | `eye-irritation` | itchy eyes, watery eyes, eye irritation, dry eyes |
| **Urinary Discomfort** | `urinary-discomfort` | painful urination, pain when urinating, burning when i pee, burning urination, urinary discomfort |
| **Urinary Frequency** | `urinary-frequency` | frequent urination, urinary urgency, peeing frequently, urinating frequently |
| **Pelvic Pain** | `pelvic-pain` | pelvic pain, pelvic cramps, my pelvis hurts |
| **Dry Skin** | `dry-skin` | dry skin, skin feels dry |
| **Bruising** | `bruising` | bruising, bruises, easy bruising |
| **Menstrual Symptoms** | `menstrual-symptoms` | pms, premenstrual symptoms, breast tenderness, period symptoms |
| **Hot Flashes** | `hot-flashes` | hot flash, hot flashes, night sweats |
| **Anxiety** | `anxiety` | anxious, anxiety, panic attack, panicking |
| **Stress** | `stress` | stressed, stress |
| **Malaise** | `malaise` | unwell, under the weather, generally unwell |
| **Hunger** | `hunger` | hungry, hunger |
| **Fullness** | `fullness` | stuffed, too full, fullness, full |
| **Sleep Shift (Poor)** | `sleep` | poor sleep, bad sleep, restless sleep, insomnia, sleep disruption, slept poorly, slept badly, difficulty sleeping, trouble sleeping, poor quality sleep |
| **Sleep Shift (Good)** | `sleep` | rested, good sleep, great sleep, slept well |
| **Skin breakout** | `skin` | skin breakout, skin flare-up, acne breakout, acne, breakout, breakouts, pimple, pimples |
| **Cravings** | `cravings` | craving, cravings, food craving, food cravings, sugar cravings |
| **Digestive Shift** | `digestive-shift` | digestive shift, stool change, stool changes, bowel change, bowel changes |

---

## 🧪 5. Additive Concerns & E-Number Categories (`AdditiveConcernDb`)

The app maintains a gut-centric reference database mapping E-numbers and common additive names to concern levels (`higher`, `moderate`, `low`, `unknown`). Used by `ScannerScoreService` and scan result views.

### Additive Concern Categories

1. **Emulsifiers & Thickener Gums:**
   - *Higher Concern:* E407 (Carrageenan), E466 (Carboxymethylcellulose / CMC), Polysorbate 80 (E433).
   - *Moderate Concern:* E412 (Guar Gum), E415 (Xanthan Gum), E410 (Locust Bean Gum), Soy Lecithin.
2. **Artificial Sweeteners:**
   - *Higher Concern:* E951 (Aspartame), E955 (Sucralose), E954 (Saccharin), E950 (Acesulfame K).
   - *Moderate Concern:* Sorbitol (E420), Maltitol (E965), Erythritol (E968), Xylitol (E967).
3. **Preservatives & Synthetic Nitrates:**
   - *Higher Concern:* E250 (Sodium Nitrite), E251 (Sodium Nitrate), BHA (E320), BHT (E321), E211 (Sodium Benzoate).
   - *Moderate Concern:* E202 (Potassium Sorbate), E220 (Sulfur Dioxide).
4. **Artificial Food Dyes & Colors:**
   - *Higher Concern:* E129 (Allura Red / Red 40), E102 (Tartrazine / Yellow 5), E110 (Sunset Yellow / Yellow 6), E133 (Brilliant Blue / Blue 1), E171 (Titanium Dioxide).
5. **Flavor Enhancers & Industrial Acids:**
   - *Moderate Concern:* E621 (Monosodium Glutamate / MSG), E338 (Phosphoric Acid).
   - *Low Concern:* E300 (Ascorbic Acid / Vitamin C), Citric Acid (E330).

---

## 🌸 6. Cycle Sync Phases & Guidance (`AppConfigData.cyclePhases`)

When Cycle Sync is enabled in Profile or Onboarding, the app adjusts food recommendations according to the active phase.

| Cycle Phase | Duration / Timing | Hormonal Context | Focus Nutrients & Food Guidance |
|---|---|---|---|
| **Menstrual Phase** | Days 1–5 | Low estrogen & progesterone | Replenish iron, zinc, hydration, anti-inflammatory foods (berries, pumpkin seeds, herbal teas, cooked warm meals). |
| **Follicular Phase** | Days 6–13 | Rising estrogen & steady energy | Light, fresh foods, fiber-dense vegetables, sprouted grains, fermented foods, healthy fats (chia, broccoli, green tea). |
| **Ovulatory Phase** | Days 14–17 | Estrogen peak | Glutathione-rich greens, raw vegetables, berries, avocado, coconut water, anti-inflammatory antioxidants. |
| **Luteal Phase** | Days 18–28 | High progesterone | Magnesium-rich foods (dark chocolate, sweet potato, seeds), complex carbs to manage cravings and support transit time. |

---

## 📊 7. GutGood Score Generation Logic & Requirements (`GutScoreCalculatorService`)

> **Dedicated Scoring & Breakdown Guide:** For the complete 3-pillar math formula and AI vision benchmark ranges, see [`GUTGOOD_SCORING_AND_BREAKDOWN_GUIDE.md`](file:///Volumes/Data/SVN/gutgood_app/Source/gutgood_app/docs/GUTGOOD_SCORING_AND_BREAKDOWN_GUIDE.md).

The **GutGood Score** (`0–100`) evaluates the gut quality of logged food and tracks a user's overall gut-health score over time. It operates on two distinct levels: **Individual Food Scoring** and **User Aggregate Scoring**.

### 7.1 Recommended GutGood Scoring Scale (`GutScoreBand`)

| Score Range | Score Band Label | Description | Visual Color Code |
|---|---|---|---|
| **80 – 100** | **Excellent** | High nutritional quality | Green (`#10B981`) |
| **60 – 79** | **Good** | Provides meaningful nutritional benefits | Light Green (`#84CC16`) |
| **50 – 59** | **Moderate** | Mixed nutritional quality | Yellow (`#EAB308`) |
| **25 – 49** | **Limited** | Less nutritious, occasional choices | Orange (`#F97316`) |
| **0 – 24** | **Very limited** | Minimal nutritional value | Red (`#EF4444`) |

---

### 7.2 Individual Food / Product Score Requirements (`0–100`)

When a barcode is scanned or a meal photo is analyzed, the food item's `ScanResult.score` is generated using four primary inputs:

| Score Component | Required Data & Values | Scoring Impact & Logic |
|---|---|---|
| **Nutri-Score Grade** | Grade `A`, `B`, `C`, `D`, `E` or `nutriscoreScore` points | **Base Score Anchor:**<br>• `Grade A`: `80–100` (High nutrition quality)<br>• `Grade B`: `60–79` (Good quality)<br>• `Grade C`: `50–59` (Moderate quality)<br>• `Grade D`: `25–49` (Limited quality)<br>• `Grade E`: `0–24` (Very limited / high risk) |
| **NOVA Processing Group** | Integer `1`, `2`, `3`, `4` (`novaGroup`) | **Processing Modifier:**<br>• `NOVA 1` (Unprocessed / Whole): `+10 to +15` point boost.<br>• `NOVA 2 & 3` (Processed): Neutral to moderate penalty.<br>• `NOVA 4` (Ultra-Processed Food / UPF): Heavy penalty (capped at 45 max). |
| **Nutrient Levels** | `effectiveNutrientLevels`<br>(`sugars`, `salt`/`sodium`, `saturatedFat`, `fiber` grams) | **Nutrient Penalties:**<br>• `High Sugars` ➔ Score deduction.<br>• `High Sodium` ➔ Score deduction.<br>• `Fiber` ➔ Score boost. |
| **Additive Concerns** | `additiveConcerns` list (E-Numbers & concern levels) | **Additive Risk:**<br>• Presence of `higher` concern additives ➔ Score deduction. |

---

### 7.3 User Aggregate GutGood Score Generation (`0–100`)

The user's overall dashboard score (*e.g., 62/100*) is calculated deterministically by `GutScoreCalculatorService` using confirmed food log history:

1. **Confirmed Consumption Filter:**
   - Considers **ONLY** confirmed consumed food logs (`confirmedFoodScans` and `confirmedFoodMeals`). Unconfirmed or deleted scans are excluded.
2. **28-Day Continuity Window:**
   - Evaluates a 28-day rolling window (`continuityStart` = `asOf - 27 days` through `asOf`).
   - For each calendar day in the 28-day window:
     $$\text{Daily Score} = \text{Average of all scored food items logged on that calendar day}$$
   - Unscored/unlogged days remain `0` and are **not fabricated**.
3. **Active Scored Days Mean:**
   $$\text{User GutGood Score} = \frac{\sum \text{Daily Scores of Active Logged Days}}{\text{Count of Active Logged Days}}$$
   - Unlogged days are excluded from the denominator so users are not penalized for days they did not log.

---

### 7.4 Breakdown Influencers in "Why This Score?" Screen (`ScoreBreakdownScreen`)

The active score is explained by evaluating the confirmed scans in the 28-day window across 4 core factors:

| Factor Card | Required Input Data | Signal Logic |
|---|---|---|
| **Added sugars** | `scan.effectiveNutrientLevels.sugars` | `High` level ➔ Flags `Higher` badge concern. |
| **Additives** | `scan.novaGroup == '4'` & `scan.additiveConcerns` | Ultra-processed foods or high-risk additives ➔ Flags `Higher` badge. |
| **Sodium** | `scan.effectiveNutrientLevels.salt` | `High` salt level ➔ Flags `Higher` badge. |
| **Fiber & whole foods** | `scan.nutrients.fiber` & comparing `NOVA 1-2` vs `NOVA 4` | If ultra-processed foods (`NOVA 4`) outweigh whole foods ➔ Flags `Higher` badge. |

---

## 🌐 8. Application URLs & Network Endpoints Reference

Catalog of all HTTP/HTTPS endpoints, backend services, external APIs, CDN image providers, and legal web pages utilized across the GutGood application.

### 8.1 Backend Services & Authentication Endpoints

| URL / Endpoint Pattern | Service / Purpose | Why & When Used | Source Code Location |
|---|---|---|---|
| `https://us-central1-gutgood-app-9242d.cloudfunctions.net/aiProxy` | **AI Proxy Cloud Function** | Secure Firebase Cloud Function proxy for OpenAI vision analysis, chat turns, and prompt generation. Keeps API keys off client devices. Overridable via Firebase Remote Config (`ai_proxy_url`). | `ApiConstants.aiProxyUrl`<br>`lib/core/constants/api_constants.dart` |
| `https://gutgood-app-9242d.firebaseapp.com/auth-completed` | **Firebase Auth Magic Link Redirect** | Authorized redirect domain for Firebase Passwordless Email / Magic Link authentication completion flow. | `ApiConstants.magicLinkUrl`<br>`lib/core/constants/api_constants.dart` |
| `https://gutgood.app` | **App User-Agent Identifier** | Custom User-Agent identification URL sent with Open Food Facts and external HTTP headers to comply with API usage rules and prevent IP rate-limiting or blocking. | `ApiConstants.userAgent`<br>`lib/core/constants/api_constants.dart` |

---

### 8.2 Third-Party APIs & External Data Services

| URL / Endpoint Pattern | Service / Purpose | Why & When Used | Source Code Location |
|---|---|---|---|
| `https://search.openfoodfacts.org/search` | **Open Food Facts Search API** | Search-a-licious REST endpoint for querying packaged food items by name, brand, or ingredient terms during food database searches. | `OffServiceImpl.searchProductsByName`<br>`lib/infrastructure/open_food_facts/off_service.dart` |
| `https://api.pexels.com/v1/search` | **Pexels REST API** | Default image provider for fetching high-quality, curated food dish photography across food swap cards, meal logging options, and recipe suggestions. Enabled by default in app preferences and Remote Config. | `PexelsService._fetchImage`<br>`lib/core/services/pexels_service.dart` |
| `http://ip-api.com/json` | **IP Geolocation API** | Performs IP-based country lookup on startup to determine user country code (e.g., `US`, `GB`) for currency formatting and regional nutrition defaults when device locale is insufficient. | `AppServiceImpl.lookupUserCountry`<br>`lib/infrastructure/platform/app_service.dart` |

---

### 8.3 Food Photography & CDN Image Sources

| URL / Endpoint Pattern | Service / Purpose | Why & When Used | Source Code Location |
|---|---|---|---|
| `https://www.themealdb.com/images/ingredients/{ingredient}-Small.png` | **TheMealDB Ingredient CDN** | Delivers individual ingredient cutout icons (e.g. Avocado, Tomatoes, Milk) for food detail ingredient lists and chip views. | `ImageUtils.getTheMealDbIngredientImageUrl`<br>`lib/core/utils/image_utils.dart` |
| `https://tse2.mm.bing.net/th?q={query}&w=400&h=400` | **Bing Image Search CDN (Fallback)** | Synchronous fallback image generator that formats search keywords (filtering out brand/place collisions) to render dish thumbnails when Pexels is disabled or unreachable. | `ImageUtils.getFallbackDynamicImageUrl`<br>`lib/core/utils/image_utils.dart` |
| `https://images.unsplash.com/photo-...` | **Unsplash Food Photography** | Sample food photography URLs used for mock chat history, 30-day timeline previews, and showcase scan examples in debug/demo builds. | `debug_mock_chat_history.dart`<br>`debug_mock_showcase_scans.dart`<br>`debug_mock_thirty_days.dart`<br>`lib/features/profile/data/services/` |

---

### 8.4 Legal, Company & Web Links

| URL / Endpoint Pattern | Purpose & Web Page | Why & When Used | Source Code Location |
|---|---|---|---|
| `https://macymind.com` | **Company Homepage, Privacy Policy & Terms** | Default web landing page for About Us (`aboutUsUrl`), Privacy Policy (`privacyPolicyUrl`), and Terms & Conditions (`termsConditionUrl`) displayed in **Profile → Legal & About** and Onboarding paywall links. | `ConfigServiceImpl`<br>`lib/core/services/config_service.dart` |

---

## 🔗 9. Source Code File Locations

- **GutGood Score Calculator Service:** `lib/core/services/gut_score_calculator_service.dart`
- **Score Breakdown & Factor Screen:** `lib/features/insights/presentation/pages/score_breakdown_screen.dart`
- **API & Endpoint Constants:** `lib/core/constants/api_constants.dart`
- **Config & Web Links Service:** `lib/core/services/config_service.dart`
- **App Options & Reference Data:** `lib/core/constants/app_config_data.dart`
- **Explicit Symptom Detector & Catalog:** `lib/core/ai/classification/explicit_symptom_report_detector.dart`
- **Additive Concerns Reference DB:** `lib/core/data/additive_concern_db.dart`
- **Cycle Sync Guidance & Data:** `lib/features/profile/presentation/data/cycle_sync_data.dart`
- **Personalization AI Guidance Rules:** `lib/core/ai/prompts/ai_personalization_context.dart`
- **Open Food Facts Service:** `lib/infrastructure/open_food_facts/off_service.dart`
- **Food Image Utilities & Bing CDN:** `lib/core/utils/image_utils.dart`
- **Pexels Service:** `lib/core/services/pexels_service.dart`
- **Platform IP Geolocation Service:** `lib/infrastructure/platform/app_service.dart`

