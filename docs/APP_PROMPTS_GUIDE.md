# GutGood AI Prompt Templates and Context Catalog Guide

This document provides a comprehensive mapping of all AI system prompts, mode prompts, vision classifiers, intent detection prompts, and contextual prompt builders used in the **GutGood** Flutter application and AI Proxy server.

---

## Table of Contents
* [Core Prompt Framework and Orchestrators](#core-prompt-framework-and-orchestrators)
* [Vision and Super Scanner Prompts](#vision-and-super-scanner-prompts)
* [Chat Intent and Conversational Mode Prompts](#chat-intent-and-conversational-mode-prompts)
* [Personalization Safety and Cycle Sync Prompts](#personalization-safety-and-cycle-sync-prompts)
* [Insights and Recommendation Prompts](#insights-and-recommendation-prompts)

---

## Core Prompt Framework and Orchestrators

### `PromptCatalog` (`Prompts`)
* **File:** [prompt_catalog.dart](file:///Volumes/Data/SVN/gutgood_app/Source/gutgood_app/lib/core/ai/prompts/prompt_catalog.dart)
* **Associated Feature / Screen(s):** AI Chat Screen, Super Scanner, Background AI Analysis Services.
* **When Used:**
  * When constructing system instructions for chat prompts (`Prompts.chatSystemInstruction(...)`).
  * When preparing vision scan analysis prompts (`Prompts.mealSnapInstruction()`, `Prompts.barcodeInstruction()`, etc.).
  * During intent detection and image mode classification.
* **Why Used & Intent:** Master catalog that dynamically assembles AI system instructions based on intent, vision mode, user profile settings (name, goals, sensitivities, cycle sync phase, AI preferences), and schema rules (`[GUTGOOD_DATA]` block output protocol).

### `ChatPromptContext`
* **File:** [chat_prompt_context.dart](file:///Volumes/Data/SVN/gutgood_app/Source/gutgood_app/lib/features/chat/domain/services/chat_prompt_context.dart)
* **Associated Feature / Screen(s):** AI Chat Screen (`ChatScreen`).
* **When Used:** Immediately before sending a user message to the AI Proxy.
* **Why Used & Intent:** Builds the rich dynamic user context string injected into the AI prompt turn. Compiles user profile parameters, active cycle phase, sensitivities, dietary goals, recent meal logs, recent symptom logs, and local timezone offset.

### `ModePrompts`
* **File:** [mode_prompts.dart](file:///Volumes/Data/SVN/gutgood_app/Source/gutgood_app/lib/core/ai/prompts/mode_prompts.dart)
* **Associated Feature / Screen(s):** Super Scanner (`SuperScannerScreen`).
* **When Used:** Selecting camera mode (Meal Snap, Ingredient Label, Restaurant Menu, Barcode).
* **Why Used & Intent:** Combines shared vision safety rules, mode-specific analysis instructions, and JSON output schema contracts for camera scan turns.

---

## Vision and Super Scanner Prompts

### `MealSnapPrompt`
* **File:** [meal_snap_prompt.dart](file:///Volumes/Data/SVN/gutgood_app/Source/gutgood_app/lib/core/ai/prompts/mode_prompts/meal_snap_prompt.dart)
* **Associated Feature / Screen(s):** Super Scanner (Meal Snap Mode), AI Chat (Photo Attachment).
* **When Used:** User takes or uploads a photo of a plated meal or food dish.
* **Why Used & Intent:** Instructs Gemini Vision to identify food items, estimate portion sizes, calculate gut health score (0-100), extract nutrients, and output a structured `MealLog` and `ScanResult`.

### `ProductAnalysisPrompt`
* **File:** [product_analysis_prompt.dart](file:///Volumes/Data/SVN/gutgood_app/Source/gutgood_app/lib/core/ai/prompts/mode_prompts/product_analysis_prompt.dart)
* **Associated Feature / Screen(s):** Super Scanner (Barcode & Product Analysis Mode).
* **When Used:** User scans a product barcode or uploads a product photo.
* **Why Used & Intent:** Evaluates packaged food products, NOVA ultra-processing level, ingredients, health alerts, and gut score impact based on AI vision analysis and product metadata.

### `IngredientsLabelPrompt`
* **File:** [ingredients_label_prompt.dart](file:///Volumes/Data/SVN/gutgood_app/Source/gutgood_app/lib/core/ai/prompts/mode_prompts/ingredients_label_prompt.dart)
* **Associated Feature / Screen(s):** Super Scanner (Ingredient Label Mode).
* **When Used:** User takes a photo of an ingredient or nutrition facts label.
* **Why Used & Intent:** Audits readable label text to extract ingredients, highlight problematic additives/allergens, and list dietary concerns without hallucinating unreadable facts.

### `RestaurantMenuPrompt`
* **File:** [restaurant_menu_prompt.dart](file:///Volumes/Data/SVN/gutgood_app/Source/gutgood_app/lib/core/ai/prompts/mode_prompts/restaurant_menu_prompt.dart)
* **Associated Feature / Screen(s):** Super Scanner (Restaurant Menu Mode).
* **When Used:** User takes a photo of a restaurant menu.
* **Why Used & Intent:** Parses visible menu dishes, prices, descriptions, and highlights top gut-friendly recommendations tailored to the user's sensitivities.

### `ImageClassificationPrompt`
* **File:** [image_classification_prompt.dart](file:///Volumes/Data/SVN/gutgood_app/Source/gutgood_app/lib/core/ai/prompts/mode_prompts/image_classification_prompt.dart)
* **Associated Feature / Screen(s):** AI Chat Screen (Image Router).
* **When Used:** When an image is attached to a chat turn to determine whether it is a meal, barcode, ingredient label, restaurant menu, or non-food item.
* **Why Used & Intent:** Single-pass image router that returns the detected `image_mode` (`MEAL_SNAP`, `INGREDIENTS_LABEL`, `RESTAURANT_MENU`, `BARCODE`, `UNKNOWN`) and intent.

### `ImageQuestionPrompt`
* **File:** [image_question_prompt.dart](file:///Volumes/Data/SVN/gutgood_app/Source/gutgood_app/lib/core/ai/prompts/mode_prompts/image_question_prompt.dart)
* **Associated Feature / Screen(s):** AI Chat Screen.
* **When Used:** User attaches an image and asks a specific follow-up question about it (e.g. *"Is this meal high in FODMAPs?"*).
* **Why Used & Intent:** Directs the AI to answer the specific text question about the image while embedding structured scan/meal data blocks.

### `VisionSafetyPrompt` and `UnknownVisionPrompt`
* **Files:** [vision_safety_prompt.dart](file:///Volumes/Data/SVN/gutgood_app/Source/gutgood_app/lib/core/ai/prompts/mode_prompts/vision_safety_prompt.dart) and [unknown_vision_prompt.dart](file:///Volumes/Data/SVN/gutgood_app/Source/gutgood_app/lib/core/ai/prompts/mode_prompts/unknown_vision_prompt.dart)
* **Associated Feature / Screen(s):** Super Scanner and AI Chat Vision Pipeline.
* **When Used:** When a non-food or unidentifiable image is captured/uploaded.
* **Why Used & Intent:** Enforces safety guidelines preventing medical diagnosis of skin conditions/bodily fluids, and provides polite fallback guidance when images cannot be visually recognized.

---

## Chat Intent and Conversational Mode Prompts

### `IntentDetectionPrompt`
* **File:** [intent_detection_prompt.dart](file:///Volumes/Data/SVN/gutgood_app/Source/gutgood_app/lib/core/ai/prompts/mode_prompts/intent_detection_prompt.dart)
* **Associated Feature / Screen(s):** AI Proxy / Intent Router.
* **When Used:** At the beginning of a user chat turn to classify intent (`MEAL_RATING`, `MEAL_PLANNING`, `SYMPTOM_ANALYSIS`, `MEAL_SWAPS`, `INFORMATIONAL_CHAT`, etc.).
* **Why Used & Intent:** Route user prompts to the appropriate specialized system prompt instructions for optimal response structure.

### `InformationalChatPrompt`
* **File:** [informational_chat_prompt.dart](file:///Volumes/Data/SVN/gutgood_app/Source/gutgood_app/lib/core/ai/prompts/mode_prompts/informational_chat_prompt.dart)
* **Associated Feature / Screen(s):** AI Chat Screen.
* **When Used:** General nutrition or gut health Q&A (e.g. *"What are prebiotics?"*).
* **Why Used & Intent:** Instructs the AI to act as an empathetic, evidence-backed gut health guide providing concise, practical answers without generating unnecessary log blocks.

### `MealRatingPrompt`
* **File:** [meal_rating_prompt.dart](file:///Volumes/Data/SVN/gutgood_app/Source/gutgood_app/lib/core/ai/prompts/mode_prompts/meal_rating_prompt.dart)
* **Associated Feature / Screen(s):** AI Chat Screen.
* **When Used:** User describes a meal or food intake in text (e.g. *"I ate oatmeal with chia seeds and almond milk"*).
* **Why Used & Intent:** Analyzes text meal descriptions, computes gut impact score, highlights positive/concerning ingredients, and emits a structured `[GUTGOOD_DATA]` block with a `MealLog`.

### `MealPlanningPrompt`
* **File:** [meal_planning_prompt.dart](file:///Volumes/Data/SVN/gutgood_app/Source/gutgood_app/lib/core/ai/prompts/mode_prompts/meal_planning_prompt.dart)
* **Associated Feature / Screen(s):** AI Chat Screen / Meal Planning Flow.
* **When Used:** User requests meal plans, prep ideas, or grocery recommendations.
* **Why Used & Intent:** Generates personalized gut-healthy meal plans aligned with user goals, sensitivities, and cycle phase.

### `MealSwapsPrompt`
* **File:** [meal_swaps_prompt.dart](file:///Volumes/Data/SVN/gutgood_app/Source/gutgood_app/lib/core/ai/prompts/mode_prompts/meal_swaps_prompt.dart)
* **Associated Feature / Screen(s):** AI Chat Screen / Food Swap Suggestions.
* **When Used:** User asks for healthier alternatives for trigger foods (e.g. *"What can I replace dairy milk with?"*).
* **Why Used & Intent:** Provides 2-3 specific, gut-friendly food swaps with nutrition comparisons and health benefit explanations.

### `ProductAnalysisPrompt` and `ProductComparisonPrompt`
* **Files:** [product_analysis_prompt.dart](file:///Volumes/Data/SVN/gutgood_app/Source/gutgood_app/lib/core/ai/prompts/mode_prompts/product_analysis_prompt.dart) and [product_comparison_prompt.dart](file:///Volumes/Data/SVN/gutgood_app/Source/gutgood_app/lib/core/ai/prompts/mode_prompts/product_comparison_prompt.dart)
* **Associated Feature / Screen(s):** AI Chat Screen.
* **When Used:** User asks to analyze a specific packaged product or compare two products side-by-side.
* **Why Used & Intent:** Instructs the AI to evaluate ingredient quality, additive risks, and compare nutrient breakdowns.

### `SymptomAnalysisPrompt`
* **File:** [symptom_analysis_prompt.dart](file:///Volumes/Data/SVN/gutgood_app/Source/gutgood_app/lib/core/ai/prompts/mode_prompts/symptom_analysis_prompt.dart)
* **Associated Feature / Screen(s):** AI Chat Screen / Symptom Logging.
* **When Used:** User describes a digestive symptom (e.g. *"I have severe bloating after lunch"*).
* **Why Used & Intent:** Provides empathetic advice, asks clarifying questions, and emits a structured `SymptomLog` block for tracking in the user's journal.

### `HealthAssessmentPrompt` and `WeightSupportPrompt`
* **Files:** [health_assessment_prompt.dart](file:///Volumes/Data/SVN/gutgood_app/Source/gutgood_app/lib/core/ai/prompts/mode_prompts/health_assessment_prompt.dart) and [weight_support_prompt.dart](file:///Volumes/Data/SVN/gutgood_app/Source/gutgood_app/lib/core/ai/prompts/mode_prompts/weight_support_prompt.dart)
* **Associated Feature / Screen(s):** AI Chat Screen.
* **When Used:** User discusses overall health assessment, weight goals, or metabolic health.
* **Why Used & Intent:** Guides AI responses around metabolic health, satiety, and gut microbiome balance without restrictive dieting advice.

---

## Personalization Safety and Cycle Sync Prompts

### `CycleSyncPrompt`
* **File:** [cycle_sync_prompt.dart](file:///Volumes/Data/SVN/gutgood_app/Source/gutgood_app/lib/core/ai/prompts/mode_prompts/cycle_sync_prompt.dart)
* **Associated Feature / Screen(s):** Super Scanner, AI Chat, Cycle Sync Card.
* **When Used:** When the user has Cycle Sync enabled and a cycle phase (Menstrual, Follicular, Ovulatory, Luteal) is active.
* **Why Used & Intent:** Injects menstrual cycle phase context and generates phase-specific nutritional observations (`CycleInsight`) without making medical claims.

### `PersonalizationRulesPrompt`
* **File:** [personalization_rules_prompt.dart](file:///Volumes/Data/SVN/gutgood_app/Source/gutgood_app/lib/core/ai/prompts/mode_prompts/personalization_rules_prompt.dart)
* **Associated Feature / Screen(s):** AI Chat and Vision Pipeline.
* **When Used:** On every AI turn where user profile goals or sensitivities are present.
* **Why Used & Intent:** Enforces strict adherence to user sensitivities (e.g. flag gluten if user is Gluten-Free) and tailors tone to the user's selected preferences.

### `GeneralRulesPrompt`
* **File:** [general_rules_prompt.dart](file:///Volumes/Data/SVN/gutgood_app/Source/gutgood_app/lib/core/ai/prompts/mode_prompts/general_rules_prompt.dart)
* **Associated Feature / Screen(s):** Global AI Core.
* **When Used:** Included in every single AI prompt.
* **Why Used & Intent:** Defines the AI identity ("GutGood Health Assistant"), core philosophy, strict medical disclaimers, evidence discipline, and output formatting rules.

### `PromptFormattingRules` and `SummarizationPrompt`
* **Files:** [prompt_formatting_rules.dart](file:///Volumes/Data/SVN/gutgood_app/Source/gutgood_app/lib/core/ai/prompts/mode_prompts/prompt_formatting_rules.dart) and [summarization_prompt.dart](file:///Volumes/Data/SVN/gutgood_app/Source/gutgood_app/lib/core/ai/prompts/mode_prompts/summarization_prompt.dart)
* **Associated Feature / Screen(s):** Chat History Summarizer.
* **When Used:** Background chat summary generator.
* **Why Used & Intent:** Summarizes recent user chat history into a compact context string for future turns while preserving strict `[GUTGOOD_DATA]` JSON block formatting.

---

## Insights and Recommendation Prompts

### `BetterFoodSwapsPrompt`
* **File:** [better_food_swaps_prompt.dart](file:///Volumes/Data/SVN/gutgood_app/Source/gutgood_app/lib/features/insights/domain/services/better_food_swaps_prompt.dart)
* **Associated Feature / Screen(s):** Food Swap Screen, Pattern Details.
* **When Used:** Generating personalized food swap alternatives for detected symptom trigger foods.
* **Why Used & Intent:** Generates structured food alternatives with nutrition breakdown (`SwapNutrition`), key benefit tags, and ingredient details.

### `FullAnalysisPrompt`
* **File:** [full_analysis_prompt.dart](file:///Volumes/Data/SVN/gutgood_app/Source/gutgood_app/lib/core/ai/prompts/mode_prompts/full_analysis_prompt.dart)
* **Associated Feature / Screen(s):** Super Scanner (Meal Snap Mode).
* **When Used:** Executing multi-item meal image analysis.
* **Why Used & Intent:** Directs the AI to break down complex meal photos item-by-item, identifying primary ingredients, potential triggers, and overall gut impact score.
