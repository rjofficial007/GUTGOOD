# GutGood App Data Models and UI Mapping Guide

This document provides a comprehensive mapping of all data models used in the **GutGood** Flutter application. It details **where** (which screen/flow), **when** (trigger/lifecycle event), and **why** (purpose/domain role) each model is used across the codebase.

---

## Table of Contents
* [User and Authentication Models](#user-and-authentication-models)
* [AI Protocol and Chat Models](#ai-protocol-and-chat-models)
* [Super Scanner and Product Scan Models](#super-scanner-and-product-scan-models)
* [Insights Gut Score and Pattern Recognition Models](#insights-gut-score-and-pattern-recognition-models)
* [Journal and Log Models](#journal-and-log-models)
* [Notification and Navigation Models](#notification-and-navigation-models)
* [Media Models](#media-models)

---

## User and Authentication Models

### `UserProfile`
* **File:** [user_profile.dart](file:///Volumes/Data/SVN/gutgood_app/Source/gutgood_app/lib/core/models/user/user_profile.dart)
* **Target Screen(s) / Flow(s):** Onboarding Screen, Profile Screen, Home Dashboard, AI Chat Screen, Settings.
* **When Used:**
  * App launch during Firebase Auth state initialization.
  * Profile settings update or onboarding wizard completion.
  * Subscription status updates (Free vs. Premium).
* **Why Used:** Represents the central authenticated user profile in Firestore. Stores user goals, sensitivities, lifestyle factors, cycle sync status, gut score, streak counters, and nested `NotificationPreferences` / `AiPreferences`.

### `AuthUser`
* **File:** [auth_user.dart](file:///Volumes/Data/SVN/gutgood_app/Source/gutgood_app/lib/features/auth/domain/entities/auth_user.dart)
* **Target Screen(s) / Flow(s):** Login Screen, Signup Screen, Splash Screen.
* **When Used:** During authentication state changes (Firebase Auth sign-in, sign-up, or session restore).
* **Why Used:** Clean Architecture domain entity encapsulating the active user's credentials, email verification status, and provider ID.

### `AuthMergeConflictData`
* **File:** [auth_merge_conflict_data.dart](file:///Volumes/Data/SVN/gutgood_app/Source/gutgood_app/lib/core/models/user/auth_merge_conflict_data.dart)
* **Target Screen(s) / Flow(s):** Guest-to-Permanent Account Merge Conflict Dialog.
* **When Used:** Triggered when an anonymous guest session attempts to link or sign in with a Google/Apple account tied to an existing permanent UID.
* **Why Used:** Holds anonymous UID, permanent UID, email, and attempted provider to allow the user to resolve data merging without data loss.

### `NotificationPreferences`
* **File:** [notification_preferences.dart](file:///Volumes/Data/SVN/gutgood_app/Source/gutgood_app/lib/core/models/user/notification_preferences.dart)
* **Target Screen(s) / Flow(s):** Notifications Settings Screen (`NotificationsScreen`).
* **When Used:**
  * Loading user settings in `NotificationsScreen`.
  * Saving toggles (Enable All, Pattern Alerts, Post-Meal Check-Ins, Insight Summaries) to Firestore and `SharedPreferences`.
* **Why Used:** Strongly-typed model for user-configurable push and local notification preferences.

### `AiPreferences`
* **File:** [ai_preferences.dart](file:///Volumes/Data/SVN/gutgood_app/Source/gutgood_app/lib/core/models/user/ai_preferences.dart)
* **Target Screen(s) / Flow(s):** Profile Settings / AI Customization Screen.
* **When Used:** When the user customizes AI response length, detail level, tone, or standing health notes.
* **Why Used:** Encapsulates AI configuration options injected server-side into all prompt turns by the `aiProxy` Cloud Function.

### `DailyUsage`
* **File:** [daily_usage.dart](file:///Volumes/Data/SVN/gutgood_app/Source/gutgood_app/lib/core/models/user/daily_usage.dart)
* **Target Screen(s) / Flow(s):** Super Scanner, AI Chat Screen, Paywall Screen.
* **When Used:** Checked before executing food scans or AI chat requests on free tier accounts.
* **Why Used:** Enforces freemium daily rate limits and triggers subscription upgrade paywalls when thresholds are reached.

### `HealthAlert`
* **File:** [health_alert.dart](file:///Volumes/Data/SVN/gutgood_app/Source/gutgood_app/lib/core/models/user/health_alert.dart)
* **Target Screen(s) / Flow(s):** Product Details Screen ("What to Watch" section).
* **When Used:** When displaying health/sensitivity warnings (e.g. gluten, lactose, high sugar) for scanned food products.
* **Why Used:** Encapsulates personalized allergen and health risk warnings based on the user's selected sensitivities.

---

## AI Protocol and Chat Models

### `AiAnalysisResult`
* **File:** [ai_analysis_result.dart](file:///Volumes/Data/SVN/gutgood_app/Source/gutgood_app/lib/core/ai/protocol/ai_analysis_result.dart)
* **Target Screen(s) / Flow(s):** AI Chat Screen, Super Scanner, Food/Label/Menu Analysis flow.
* **When Used:** When the `aiProxy` Cloud Function returns a structured AI response.
* **Why Used:** Unified protocol wrapper encapsulating text response, intent, scan data (`ScanResult`), meal logs, symptom logs, food swaps, menu results, structured insights, and confidence metadata.

### `AiAnalysisMetadata`
* **File:** [ai_analysis_metadata.dart](file:///Volumes/Data/SVN/gutgood_app/Source/gutgood_app/lib/core/models/ai/ai_analysis_metadata.dart)
* **Target Screen(s) / Flow(s):** AI Response Processing, Domain Event Persister, AI Response Validator.
* **When Used:** During parsing, validation, and database persistence of AI analysis turns.
* **Why Used:** Strongly-typed metadata container holding confidence scores, intent confidence, persistence flags (`requiresPersistence`), discarded swap counts, and source food names.

### `ChatMessage`
* **File:** [chat_message.dart](file:///Volumes/Data/SVN/gutgood_app/Source/gutgood_app/lib/core/models/chat/chat_message.dart)
* **Target Screen(s) / Flow(s):** AI Chat Screen (`ChatScreen`).
* **When Used:** Sending, receiving, displaying, and persisting messages in the interactive AI chat feed.
* **Why Used:** Core domain model representing a single chat message (user prompt, AI response, image attachments, embedded scan cards, and log chips).

### `ChatAttachment`
* **File:** [chat_attachment.dart](file:///Volumes/Data/SVN/gutgood_app/Source/gutgood_app/lib/core/models/chat/chat_attachment.dart)
* **Target Screen(s) / Flow(s):** AI Chat Screen Composer.
* **When Used:** Selecting or capturing images before sending a message to the AI.
* **Why Used:** Manages transient image attachments (Uint8List bytes, image type tags, upload URLs).

---

## Super Scanner and Product Scan Models

### `ScanResult`
* **File:** [scan_result.dart](file:///Volumes/Data/SVN/gutgood_app/Source/gutgood_app/lib/core/models/scans/scan_result.dart)
* **Target Screen(s) / Flow(s):** Super Scanner, Product Details Screen, Meal Details, Scan History.
* **When Used:** Rendered immediately after capturing a barcode, food photo, or ingredient label scan.
* **Why Used:** Comprehensive model storing product name, brand, score, NOVA group, nutrients, ingredients, additives, organic status, impact verdict, and structured insights.

### `ScannerCaptureResult`
* **File:** [scanner_capture_result.dart](file:///Volumes/Data/SVN/gutgood_app/Source/gutgood_app/lib/core/models/scans/scanner_capture_result.dart)
* **Target Screen(s) / Flow(s):** Super Scanner (`SuperScannerScreen`), Chat Screen (`ChatScreenState`).
* **When Used:** Returning camera photo capture bytes from the scanner modal back to the caller screen.
* **Why Used:** Strongly-typed bridge holding the selected `ScannerMode` (`food`, `barcode`, `label`, `menu`) and raw image bytes.

### `MenuScanResult` and `MenuItemResult`
* **File:** [menu_scan_result.dart](file:///Volumes/Data/SVN/gutgood_app/Source/gutgood_app/lib/core/models/scans/menu_scan_result.dart)
* **Target Screen(s) / Flow(s):** Menu Scan Screen, Restaurant Menu Details.
* **When Used:** Scanning restaurant menus to evaluate dishes against user sensitivities.
* **Why Used:** Encapsulates restaurant name, categories, menu items, prices, dietary tags, and gut impact.

### `StructuredInsight`
* **File:** [structured_insight.dart](file:///Volumes/Data/SVN/gutgood_app/Source/gutgood_app/lib/core/models/scans/structured_insight.dart)
* **Target Screen(s) / Flow(s):** Product Details Screen ("What to Watch" and "What's Working" widgets).
* **When Used:** Rendering positive factors and concern factors for a scanned product.
* **Why Used:** Provides structured positive and concern factor lists parsed from AI product analysis.

### `HistoricalScan`
* **File:** [historical_scan.dart](file:///Volumes/Data/SVN/gutgood_app/Source/gutgood_app/lib/core/models/scans/historical_scan.dart)
* **Target Screen(s) / Flow(s):** History Tab, Scan Log List.
* **When Used:** Displaying user's past scan timeline items.
* **Why Used:** Lightweight model for rendering scan history item cards efficiently.

### `NovaGroup`
* **File:** [nova_group.dart](file:///Volumes/Data/SVN/gutgood_app/Source/gutgood_app/lib/core/models/scans/nova_group.dart)
* **Target Screen(s) / Flow(s):** Product Details Screen.
* **When Used:** Displaying food ultra-processing level badge (NOVA 1 to 4).
* **Why Used:** Evaluates and formats food ultra-processing risk levels.

### `ScannerCaptureResult`
* **File:** [scanner_capture_result.dart](file:///Volumes/Data/SVN/gutgood_app/Source/gutgood_app/lib/core/models/scans/scanner_capture_result.dart)
* **Target Screen(s) / Flow(s):** Super Scanner Screen, Scanner Notifier.
* **When Used:** Capturing image frames and metadata during barcode/vision scanning sessions.
* **Why Used:** Encapsulates captured image bytes, barcode string, scanner mode, and image metadata for processing by AI vision prompts.

---

## Insights Gut Score and Pattern Recognition Models

### `AIInsight`
* **File:** [ai_insight.dart](file:///Volumes/Data/SVN/gutgood_app/Source/gutgood_app/lib/core/models/insights/ai_insight.dart)
* **Target Screen(s) / Flow(s):** Insights Tab (`InsightsTab`), Insights Dashboard.
* **When Used:** Loading weekly/monthly health insights, gut score trends, and pattern summaries.
* **Why Used:** Core aggregate domain model representing generated insights, status (`ready`, `insufficient_data`), gut score summary, healing summaries, trigger summaries, and pattern explanations.

### `BodyPattern`
* **File:** [body_pattern.dart](file:///Volumes/Data/SVN/gutgood_app/Source/gutgood_app/lib/core/models/insights/body_pattern.dart)
* **Target Screen(s) / Flow(s):** Pattern Detail Screen, Pattern Alert Notification.
* **When Used:** When the pattern engine detects a correlation between food triggers (e.g. Oats) and symptoms (e.g. Bloating).
* **Why Used:** Represents a statistical correlation pattern with confidence score, frequency, trigger, reaction, and timeframe.

### `GutScoreRecord`
* **File:** [gut_score_record.dart](file:///Volumes/Data/SVN/gutgood_app/Source/gutgood_app/lib/core/models/insights/gut_score_record.dart)
* **Target Screen(s) / Flow(s):** Home Dashboard, Insights Tab (Gut Score Gauge).
* **When Used:** Calculating or displaying the user's daily/weekly Gut Health Score.
* **Why Used:** Represents snapshot records of calculated gut health scores and breakdown factors.

### `FoodSwap`
* **File:** [food_swap.dart](file:///Volumes/Data/SVN/gutgood_app/Source/gutgood_app/lib/core/models/insights/food_swap.dart)
* **Target Screen(s) / Flow(s):** Food Swap Detail Screen, AI Chat Swap Suggestions.
* **When Used:** Recommending healthier alternative foods for detected symptom triggers.
* **Why Used:** Encapsulates source food, alternative swap foods, health benefits, nutrition comparisons (`SwapNutrition`), and ingredients.

### `PatternAlertCandidate`
* **File:** [pattern_alert_candidate.dart](file:///Volumes/Data/SVN/gutgood_app/Source/gutgood_app/lib/core/models/insights/pattern_alert_candidate.dart)
* **Target Screen(s) / Flow(s):** Background Pattern Engine Service, Notification Scheduler.
* **When Used:** Queueing candidate push/local notifications when new health patterns are discovered.
* **Why Used:** Stores notification fingerprint, body text, and `NoticingDetailArgs` before scheduling.

### `PatternDetailExplanation`
* **File:** [pattern_detail_explanation.dart](file:///Volumes/Data/SVN/gutgood_app/Source/gutgood_app/lib/core/models/insights/pattern_detail_explanation.dart)
* **Target Screen(s) / Flow(s):** Pattern Detail Modal / Screen.
* **When Used:** Viewing educational breakdown of a specific pattern trigger (why it happens, science explanation, tips, foods to try).
* **Why Used:** Provides educational breakdown content for detected food-symptom patterns.

### `RecentInsightItem`
* **File:** [recent_insight_item.dart](file:///Volumes/Data/SVN/gutgood_app/Source/gutgood_app/lib/core/models/insights/recent_insight_item.dart)
* **Target Screen(s) / Flow(s):** Home Dashboard / Quick Insight Cards.
* **When Used:** Displaying summary insight cards on the home feed.
* **Why Used:** Lightweight model for quick home feed insight widgets.

---

## Journal and Log Models

### `MealLog`
* **File:** [meal_log.dart](file:///Volumes/Data/SVN/gutgood_app/Source/gutgood_app/lib/core/models/journal/meal_log.dart)
* **Target Screen(s) / Flow(s):** Journal Tab, Food Log Modal, Chat Log Confirmation.
* **When Used:** Logging or viewing recorded meals, ingredients, photos, and consumption times.
* **Why Used:** Represents a recorded meal event used by the pattern engine for trigger analysis.

### `SymptomLog`
* **File:** [symptom_log.dart](file:///Volumes/Data/SVN/gutgood_app/Source/gutgood_app/lib/core/models/journal/symptom_log.dart)
* **Target Screen(s) / Flow(s):** Journal Tab, Symptom Log Modal, Chat Symptom Logging.
* **When Used:** Logging or viewing recorded digestive symptoms (severity 1-5, symptom type, onset time).
* **Why Used:** Represents recorded symptom events correlated against meals to detect body patterns.

### `JournalEntry`
* **File:** [journal_entry.dart](file:///Volumes/Data/SVN/gutgood_app/Source/gutgood_app/lib/core/models/journal/journal_entry.dart)
* **Target Screen(s) / Flow(s):** Daily Journal Timeline Screen.
* **When Used:** Rendering unified chronologically sorted timeline containing meals, symptoms, and scans.
* **Why Used:** Polymorphic timeline wrapper uniting meals, symptoms, and scan events.

### `HistoryCounts`
* **File:** [history_counts.dart](file:///Volumes/Data/SVN/gutgood_app/Source/gutgood_app/lib/core/models/journal/history_counts.dart)
* **Target Screen(s) / Flow(s):** Profile / Stats Header.
* **When Used:** Displaying total counts of logged meals, symptoms, and scans.
* **Why Used:** Lightweight counter data structure for profile statistics.

---

## Notification and Navigation Models

### `NotificationPayload`
* **File:** [notification_payload.dart](file:///Volumes/Data/SVN/gutgood_app/Source/gutgood_app/lib/core/models/notification/notification_payload.dart)
* **Target Screen(s) / Flow(s):** Push Notification Handler, App Deep Link Router (`NotificationPayloadRouter`).
* **When Used:** When user taps an incoming push or local notification.
* **Why Used:** Decodes push payloads into `type` and `details` map for routing to the target screen.

### `PostMealCheckInReservation`
* **File:** [post_meal_check_in_reservation.dart](file:///Volumes/Data/SVN/gutgood_app/Source/gutgood_app/lib/core/models/notification/post_meal_check_in_reservation.dart)
* **Target Screen(s) / Flow(s):** Notification Scheduler (`NotificationScheduler`).
* **When Used:** Reserving a local notification slot for post-meal symptom check-ins.
* **Why Used:** Tracks scheduled check-in day and millisecond timestamp to prevent duplicate notifications.

### `DayNotificationState`
* **File:** [day_notification_state.dart](file:///Volumes/Data/SVN/gutgood_app/Source/gutgood_app/lib/core/models/notification/day_notification_state.dart)
* **Target Screen(s) / Flow(s):** Notification Scheduler.
* **When Used:** Enforcing daily notification caps (budgeting maximum notifications per day).
* **Why Used:** Stores notification count and set of event keys dispatched on a given date.

### `RouteArguments`, `ScanResultArgs`, and `NoticingDetailArgs`
* **File:** [route_arguments.dart](file:///Volumes/Data/SVN/gutgood_app/Source/gutgood_app/lib/core/models/navigation/route_arguments.dart)
* **Target Screen(s) / Flow(s):** Navigation Router (`GoRouter` / `AppRoutes`).
* **When Used:** Passing typed arguments between screens (e.g. passing `ScanResult` to details screen).
* **Why Used:** Type-safe screen navigation argument wrappers.

---

## Media Models

### `PexelsPhoto` and `PexelsPhotoSrc`
* **File:** [pexels_photo.dart](file:///Volumes/Data/SVN/gutgood_app/Source/gutgood_app/lib/core/models/media/pexels_photo.dart)
* **Target Screen(s) / Flow(s):** Food Swap Detail Screen, Recipe Cards, Contextual Food Headers (`PexelsService`).
* **When Used:** Querying and displaying stock food photos from the Pexels REST API.
* **Why Used:** Strongly-typed representation of Pexels API photo results and resolution variants (`large2x`, `medium`, `small`, `portrait`).
