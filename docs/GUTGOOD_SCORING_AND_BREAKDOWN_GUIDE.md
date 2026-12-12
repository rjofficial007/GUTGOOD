# 📊 GutGood — Scoring System & "Why This Score" Breakdown Guide

> **Document Purpose:** Comprehensive guide explaining how the GutGood Score (`0–100`) is calculated across photo scans, barcode scans, and dashboard trends, and how the **"Why This Score"** 3-pillar breakdown card is deterministically constructed in the application.

---

## 📋 1. Executive Summary

The **GutGood Score** (`0–100`) evaluates the nutritional and gut-health quality of foods and tracks user progress over time. It operates on two distinct levels:

1. **Individual Item Scoring (`ScanResult.score`):** Evaluates a scanned food photo or barcode product.
2. **User Aggregate Dashboard Scoring (`UserProfileScorer`):** Calculates the user's overall 28-day rolling average gut score displayed on the home dashboard.

---

## 🎨 2. GutGood Scoring Scale & Bands (`GutScoreBand`)

| Score Range | Score Band Label | Impact Level | Visual Color Code | Swaps Recommended? |
|---|---|---|---|---|
| **80 – 100** | **Excellent** | Positive | Green (`#10B981`) | Omitted (unless requested) |
| **60 – 79** | **Good** | Positive / Neutral | Light Green (`#84CC16`) | Omitted (unless requested) |
| **50 – 59** | **Moderate** | Neutral | Yellow (`#EAB308`) | **Yes (3 Swaps)** |
| **25 – 49** | **Limited** | Negative | Orange (`#F97316`) | **Yes (3 Swaps)** |
| **0 – 24** | **Very Limited** | Negative | Red (`#EF4444`) | **Yes (3 Swaps)** |

---

## 🏛️ 3. The 3-Pillar Scoring Architecture

Every food item in GutGood is evaluated across three core pillars that sum to **100 points**:

```
┌────────────────────────────────────────────────────────────────────────┐
│                   TOTAL GUTGOOD SCORE (MAX 100 PTS)                    │
├──────────────────────────┬──────────────────────────┬──────────────────┤
│ 60% Nutritional Quality  │ 30% Additive Risk        │ 10% Processing   │
│ (Sugars, Fat, Salt,      │ (Chemical dyes,          │ (NOVA 1 Whole vs │
│  Fiber & Protein)        │  emulsifiers, E-codes)   │  NOVA 4 UPF)     │
└──────────────────────────┴──────────────────────────┴──────────────────┘
```

1. **60% Nutritional Quality:** Evaluates macronutrients (sugars, saturated fat, sodium, fiber, protein).
2. **30% Additive Risk:** Penalizes synthetic food dyes (Red 40, Yellow 5, Blue 1), emulsifiers (Carrageenan), artificial sweeteners (Aspartame, Sucralose), and preservatives.
3. **10% Processing Quality:** Evaluates NOVA processing level (NOVA 1 whole food vs. NOVA 4 ultra-processed food).

---

## 🔍 4. How Individual Food Scores Are Generated

### Path A: AI Vision / Meal Snap Photo Scans (Camera & Gallery)
* **Score Source:** Generated directly by the AI Vision Model in the `[GUTGOOD_DATA]` JSON block (`scan.score`).
* **Deterministic Benchmark Contract ([`PromptFormattingRules.deterministicScoreBenchmarks`](file:///Volumes/Data/SVN/gutgood_app/Source/gutgood_app/lib/core/ai/prompts/mode_prompts/prompt_formatting_rules.dart#L24)):**
  - **Sugary Sodas / Soft Drinks** *(Coca-Cola, Pepsi, Fanta)*: **10 – 20**
  - **Candies & Gummies** *(Nerds Gummy Clusters, Skittles, Sour Patch)*: **15 – 25**
  - **Spicy / Flavored Snacks** *(Takis Blue Heat, Hot Cheetos)*: **25 – 35**
  - **Chips & Salty Snacks** *(Doritos, Ruffles, Lay's)*: **30 – 45**
  - **Cookies & Candy Bars** *(Oreos, Snickers, KitKat)*: **25 – 45**
  - **Fast Food Burgers & Fried Items** *(French Fries, Fried Chicken)*: **30 – 45**
  - **Balanced Cooked Meals** *(Chicken Rice Bowl, Broccoli Casserole)*: **60 – 75**
  - **Whole / Unprocessed Meals** *(Salmon with Veggies, Fresh Salad)*: **75 – 95**
* **Preservation Rule ([`PhotoMealScorer`](file:///Volumes/Data/SVN/gutgood_app/Source/gutgood_app/lib/core/scoring/photo_meal_scorer.dart)):**
  When `isFoodPhoto = true` and `scan.scoreAvailable = true`, the app code **preserves the AI's returned score** directly.

---

### Path B: Barcode Scans & Packaged Products (Label & Product Evaluation)
* **Score Source:** Calculated deterministically in Dart code via [`YukaScore.evaluate()`](file:///Volumes/Data/SVN/gutgood_app/Source/gutgood_app/lib/core/scoring/yuka_score.dart) using label and product nutrition facts.
* **Mathematical Formula:**
  $$\text{Packaged Score} = \text{60\% Nutri-Score} + \text{30\% Additive Subscore} + \text{10\% NOVA Subscore} + \text{Organic Bonus}$$

---

### Path C: Local Fallback Engine ([`ModelUtils.computeMealScore`](file:///Volumes/Data/SVN/gutgood_app/Source/gutgood_app/lib/core/utils/model_utils.dart#L330))
If the AI score is unavailable or database nutrition data is missing, the app calculates a fallback score in local code:

```
Base Score = 60
+ Organic Certification (+10)
+ NOVA Processing Modifier (+20 for NOVA 1, -20 for NOVA 4)
+ Fiber/Protein Balance (+5 to +10 for High, -5 to -10 for Low)
- High Sugar Deduction (-15)
- High Sodium Deduction (-10)
- High Fat / Saturated Fat Deduction (-5)
- Negative Impact Override (-20)
```
*Result is clamped between 1 and 100.*

---

## 🧮 5. How "Why This Score" Breakdown Works

When a user expands the **"Why This Score"** dropdown on the [`ScanResultScreen`](file:///Volumes/Data/SVN/gutgood_app/Source/gutgood_app/lib/features/product_details/presentation/pages/scan_result_screen.dart), the app builds a 3-pillar factor list using [`ScanScoreSection._buildNormalizedFactors()`](file:///Volumes/Data/SVN/gutgood_app/Source/gutgood_app/lib/features/product_details/presentation/widgets/scan_score_section.dart#L100).

### Mathematical Normalization Algorithm

```dart
// 1. Calculate Processing Points (Max 10)
processingPts = (YukaScore.processingSubscore(novaGroup, isOrganic) * 10 / 100).round();

// 2. Calculate Additive Points (Max 30)
if (isAdditiveUnreliable && concerns.isEmpty) {
  additivePts = 15; // Assigns neutral 50% baseline for photo scans without label OCR
} else {
  additivePts = (YukaScore.additiveSubscore(concerns) * 30 / 100).round();
}

// 3. Calculate Nutritional Quality Points (Max 60)
nutritionPts = targetScore - additivePts - processingPts;
// 4. Check & Surface Active Sensitivity Conflicts (if present)
if (sensitivityConflicts.isNotEmpty) {
  factors.insert(0, ScoreFactor(
    label: 'Sensitivity Conflict · ${conflicts.join(", ")} flagged • active user preference conflict',
    delta: -25, // Red penalty indicator
    phrase: 'conflicts with active profile sensitivities',
  ));
}
```

---

### Real-World Example A: Sardines with Lemon with Fish Sensitivity Active (`Score: 45/100`)

```
┌────────────────────────────────────────────────────────────────────────┐
│                        WHY THIS SCORE BREAKDOWN                        │
├──────────────────────────────────────┬─────────────────────────────────┤
│ - Sensitivity Conflict               │ -25 pts                         │
│   Fish flagged • active conflict     │                                 │
├──────────────────────────────────────┼─────────────────────────────────┤
│ + Additives                          │ +15 / 30 pts (15 lost)          │
│   limited data                       │                                 │
├──────────────────────────────────────┼─────────────────────────────────┤
│ + Processing & Ingredients           │ +5 / 10 pts (5 lost)            │
│   Processed (NOVA 3)                 │                                 │
├──────────────────────────────────────┼─────────────────────────────────┤
│ + Nutritional Quality                │ +25 / 60 pts (35 lost)          │
│   high sodium                        │                                 │
└──────────────────────────────────────┴─────────────────────────────────┘
```

---

### Real-World Example B: Nerds Gummy Clusters (`Score: 25/100`)

```
┌────────────────────────────────────────────────────────────────────────┐
│                        WHY THIS SCORE BREAKDOWN                        │
├──────────────────────────────────────┬─────────────────────────────────┤
│ + Additives                          │ +15 / 30 pts (15 lost)          │
│   limited data                       │                                 │
├──────────────────────────────────────┼─────────────────────────────────┤
│ - Processing & Ingredients           │ 0 / 10 pts (10 lost)            │
│   Ultra-processed (NOVA 4)           │                                 │
├──────────────────────────────────────┼─────────────────────────────────┤
│ + Nutritional Quality                │ +10 / 60 pts (50 lost)          │
│   high sugar                         │                                 │
└──────────────────────────────────────┴─────────────────────────────────┘
```

#### Step-by-Step Calculation:
1. **Processing & Ingredients (`0 / 10 pts`):**
   $$\text{NOVA 4 (Ultra-Processed)} \implies 0 / 10 \text{ pts}$$
2. **Additives & Risk (`+15 / 30 pts`):**
   $$\text{Photo scan without OCR text} \implies \text{Neutral baseline } 15 / 30 \text{ pts}$$
3. **Nutritional Quality (`+10 / 60 pts`):**
   $$\text{Nutrition Pts} = \text{Target Score } (25) - \text{Additives } (15) - \text{Processing } (0) = \mathbf{10 \text{ pts}}$$
4. **Sum Check:**
   $$15 + 0 + 10 = \mathbf{25/100}$$

---

## 📈 6. User Aggregate Dashboard Score (`UserProfileScorer`)

The overall **User GutScore** displayed on the home dashboard (*e.g., 69/100*) is calculated deterministically by [`UserProfileScorer`](file:///Volumes/Data/SVN/gutgood_app/Source/gutgood_app/lib/core/scoring/user_profile_scorer.dart):

1. **28-Day Rolling Window:** Evaluates a 28-day historical window (`continuityStart` = `asOf - 27 days`).
2. **Daily Average Score:**
   $$\text{Daily Score} = \frac{\sum \text{Scores of Confirmed Consumed Meals Logged on That Day}}{\text{Count of Confirmed Meals Logged on That Day}}$$
3. **User Dashboard Score Formula:**
   $$\text{User Dashboard Score} = \frac{\sum \text{Daily Scores of Active Logged Days}}{\text{Count of Active Logged Days}}$$
4. **Unlogged Days Policy:** Unlogged days stay `0` and are **excluded from the denominator**, ensuring users are not penalized for days they did not record.

---

## 🔗 7. Key Source Code References

* **Centralized AI Benchmark Guidelines:** [`lib/core/ai/prompts/mode_prompts/prompt_formatting_rules.dart`](file:///Volumes/Data/SVN/gutgood_app/Source/gutgood_app/lib/core/ai/prompts/mode_prompts/prompt_formatting_rules.dart)
* **Full Analysis Prompt:** [`lib/core/ai/prompts/mode_prompts/full_analysis_prompt.dart`](file:///Volumes/Data/SVN/gutgood_app/Source/gutgood_app/lib/core/ai/prompts/mode_prompts/full_analysis_prompt.dart)
* **Yuka Score Engine:** [`lib/core/scoring/yuka_score.dart`](file:///Volumes/Data/SVN/gutgood_app/Source/gutgood_app/lib/core/scoring/yuka_score.dart)
* **Photo Meal Scorer:** [`lib/core/scoring/photo_meal_scorer.dart`](file:///Volumes/Data/SVN/gutgood_app/Source/gutgood_app/lib/core/scoring/photo_meal_scorer.dart)
* **Score Bands Utilities:** [`lib/core/scoring/score_bands.dart`](file:///Volumes/Data/SVN/gutgood_app/Source/gutgood_app/lib/core/scoring/score_bands.dart)
* **Fallback Scoring Engine:** [`lib/core/utils/model_utils.dart`](file:///Volumes/Data/SVN/gutgood_app/Source/gutgood_app/lib/core/utils/model_utils.dart)
* **"Why This Score" Breakdown UI:** [`lib/features/product_details/presentation/widgets/scan_score_section.dart`](file:///Volumes/Data/SVN/gutgood_app/Source/gutgood_app/lib/features/product_details/presentation/widgets/scan_score_section.dart)
* **User Profile Scorer:** [`lib/core/scoring/user_profile_scorer.dart`](file:///Volumes/Data/SVN/gutgood_app/Source/gutgood_app/lib/core/scoring/user_profile_scorer.dart)
