# 2. Technical Architecture Document

> **Project Name:** GutGood  
> **Current source alignment:** 2026-11-02 (AI result persistence reviewed)
> **Architecture Pattern:** Practical Clean Architecture (Feature-First) + Repository & UseCase Pattern
> **Document Purpose:** Engineering blueprint detailing the current source layout, dependency direction, database schemas, API architecture, and environment configuration.

---

## 1. Tech Stack

| Layer | Technology | Purpose |
|---|---|---|
| **Frontend Framework** | Flutter (Dart 3.11+) | Cross-platform iOS & Android user interface |
| **State Management** | `provider` + `ChangeNotifier` | Reactive UI state propagation |
| **Dependency Injection** | `get_it` | Service locator & singleton lifecycle management |
| **Navigation** | `go_router` | Declarative routing with `StatefulShellRoute` architecture |
| **Backend & Cloud Services** | Firebase (Auth, Firestore, Storage, Remote Config, Cloud Functions, Messaging, Crashlytics, Analytics) | User authentication, cloud database, serverless backend, and telemetry |
| **Local Persistence** | Firestore offline persistence + `shared_preferences` + file-backed outbox | Offline Firestore reads, lightweight key-value preferences, and resilient chat/image queues |
| **AI Processing** | `AiClient` in `lib/core/ai/` with `AiProxyClient` in `lib/infrastructure/ai/` via the `aiProxy` Cloud Function | Vision analysis, streaming chat responses, intent detection, structured validation, and quota-aware error handling |
| **Scoring Engine** | Centralized modules in `lib/core/scoring/` (`user_profile_scorer`, `photo_meal_scorer`, `score_bands`, `yuka_score`) | Deterministic scoring and sensitivity risk rating |
| **In-App Purchases** | RevenueCat (`purchases_flutter`) | Cross-platform subscription & entitlement management |

---

## 2. File & Folder Structure

```text
gutgood_app/
├── lib/
│   ├── app/                         # Composition root, bootstrap, router, and global theme
│   │   ├── app.dart
│   │   ├── bootstrap.dart
│   │   ├── router/                   # Feature-aware GoRouter and navigation adapter
│   │   └── theme/                    # Global theme and registered feature extensions
│   │
│   ├── core/                        # Shared models, utilities, app services, and widgets
│   │   ├── ai/                      # Client contract, proxy, prompts, protocol, validation
│   │   ├── constants/               # App constants and string catalogs
│   │   ├── data/                    # Shared additive/reference data
│   │   ├── di/                      # GetIt handle only
│   │   ├── errors/                  # SDK-neutral failure taxonomy
│   │   ├── models/                  # Shared domain and persistence models
│   │   ├── router/                  # Route values, codecs, navigation ports
│   │   ├── scoring/                 # User profile scorer, photo meal scorer, score bands, yuka score
│   │   ├── services/                # Shared app state, configuration, and policies
│   │   ├── theme/                   # AppPalette, AppTextStyles, ThemeExtensions
│   │   ├── utils/                   # Logger, haptics, date helpers, pure utilities
│   │   └── widgets/                 # Core-only reusable UI components
│   │
│   ├── infrastructure/
│   │   ├── ai/                       # Concrete AI proxy implementation
│   │   ├── firebase/                # Shared Firebase adapters and Firestore services
│   │   │   └── firestore/            # Firestore adapters and contracts
│   │   ├── payments/                # RevenueCat purchase adapter
│   │   └── platform/                # Device, connectivity, app, and platform adapters
│   │
│   ├── features/                    # Modular feature-first architecture
│   │   ├── auth/                    # Login, migration, profile access, subscriptions
│   │   ├── chat/                    # Chat orchestration, composer, outbox, tag use cases
│   │   ├── history/                 # Scan history, saved foods, journal timeline
│   │   ├── home/                    # Main shell bottom navigation
│   │   ├── insights/                # application, data, domain, semantic presentation
│   │   ├── logs/                    # Meal and symptom logging data layer
│   │   ├── onboarding/              # Onboarding, personalization, cycle sync
│   │   ├── product_details/         # Scan, additive, symptom, and swap details
│   │   ├── profile/                 # Goals, sensitivities, cycle, usage, settings
│   │   └── scanner/                 # Barcode, Meal Snap, menu, and vision flows
│   │
│   └── main.dart                    # Minimal process entry point
│
├── firebase.json                    # Firebase CLI project/deployment configuration
├── .firebaserc                       # Firebase project aliases
├── firestore.rules                   # Firestore security rules
├── storage.rules                     # Cloud Storage security rules
├── functions/                       # Firebase Cloud Functions (TypeScript)
│   ├── src/
│   │   ├── index.ts                 # Function exports
│   │   ├── ai_proxy.ts              # OpenAI HTTPS proxy with streaming & quota enforcement
│   │   ├── auth.ts                  # Magic links & account deletion
│   │   ├── config.ts                # Server-side quota rules & model config
│   │   ├── counters.ts              # Atomic usage counter updates
│   │   ├── food_images.ts           # Unlinked image cleanup
│   │   ├── lifecycle.ts             # User lifecycle triggers & cleanup crons
│   │   ├── merge.ts                 # Anonymous to permanent user data migration
│   │   ├── triggers.ts              # Firestore creation triggers
│   │   └── usage.ts                 # Daily usage calculation logic
│   └── package.json
```

### Current dependency boundaries

- `lib/app/` composes the application. Firebase initialization remains in `lib/app/bootstrap.dart`; registration modules under `lib/app/di/` are grouped by AI, Firebase, platform, external, feature services, repositories/providers, and use cases; `lib/core/di/di_instance.dart` only owns the GetIt handle.
- `lib/core/scoring/` owns the scoring engine, user profile gut scoring, photo meal scoring, and sensitivity score bands.
- `lib/infrastructure/firebase/` owns shared Firebase adapters and Firestore services. Feature repositories remain under `lib/features/*/data/repositories` and retain orchestration ownership.
- `lib/infrastructure/payments/` owns the concrete RevenueCat purchase adapter; Auth retains entitlement, paywall, and usage orchestration.
- `lib/infrastructure/platform/` owns concrete device, app-version, connectivity, sharing, review, and URL-launching integrations.
- `lib/core/ai/client/ai_client.dart` is the neutral AI contract. `lib/infrastructure/ai/ai_proxy_client.dart` is the concrete implementation and is registered as `AiClient`.
- `lib/core/ai/` contains shared AI protocol, prompt, and validation contracts and does not import feature code. Chat and Scanner use AI in their feature-owned flows. Core Insights refresh remains deterministic and makes no AI request; an explicitly user-requested, optional cross-pattern explanation may use the existing `aiProxy` after rule patterns exist in at least two areas. That narrow explanation receives only pattern summaries, never recalculates evidence or scores, and adds no Insights-specific Cloud Function. The former full AI Insights-generation pipeline remains removed; legacy Insight fields remain readable for persisted-document compatibility.
- `lib/features/insights/` uses `application/`, `data/`, `domain/`, and `presentation/` layers. The active feed is under `presentation/widgets/insight_feed/`; no standalone legacy-version compatibility directory is retained.
- `core/models/models.dart` remains a shared barrel for existing model consumers. It exports the canonical AI protocol model from `core/ai/protocol/ai_analysis_result.dart`.
- Former forwarding/deprecated facade files were removed. Internal imports must use canonical paths directly.

---

## 3. Database Schema

### 3.1 Cloud Firestore Schemas

#### Collection: `user_profiles/{uid}`
```json
{
  "uid": "string",
  "email": "string?",
  "displayName": "string?",
  "isAnonymous": "boolean",
  "isPremium": "boolean",
  "createdAt": "timestamp",
  "lastLoginAt": "timestamp",
  "healthGoals": ["string"],
  "sensitivities": ["string"],
  "cycleSync": {
    "enabled": "boolean",
    "lastPeriodDate": "timestamp?",
    "cycleLengthDays": "number"
  },
  "notificationPreferences": {
    "enableAll": "boolean",
    "patternAlerts": "boolean",
    "postMealCheckIns": "boolean",
    "insightSummaries": "boolean"
  }
}
```

#### Subcollection: `user_profiles/{uid}/chat_history/{localId}`
```json
{
  "localId": "string",
  "uid": "string",
  "role": "user | ai",
  "text": "string",
  "createdAt": "timestamp",
  "imageUrls": ["string"],
  "scanId": "string?",
  "scanPreview": "map?",
  "journalEntryIds": ["string"],
  "symptomLogs": ["map"],
  "swapData": ["map"],
  "foodMentions": ["string"],
  "symptomMentions": ["string"],
  "promptVersion": "number?"
}
```

`symptomLogs` in a chat-history document supports Chat message rehydration and context. The queryable source for History → Body & Symptoms is the separate typed symptom document in `journal_logs`; it is not discovered by querying embedded chat data. Older chat documents may still contain larger `mealLogs` or `analysisResult` fields for read compatibility.

#### Subcollection: `user_profiles/{uid}/scan_history/{scanId}`
```json
{
  "id": "string",
  "barcode": "string?",
  "productName": "string",
  "brand": "string?",
  "imageUrl": "string?",
  "novaGroup": "number (1-4)",
  "gutHealthScore": "number (0-100)",
  "additives": [
    {
      "code": "string",
      "name": "string",
      "riskLevel": "low | moderate | high"
    }
  ],
  "ingredientList": ["string"],
  "aiSummary": "string",
  "timestamp": "timestamp",
  "scanConfidence": "number (0..1)?",
  "scanVerdict": "food | non_food | uncertain?"
}
```

#### Subcollection: `user_profiles/{uid}/journal_logs/{logId}`
```json
{
  "type": "meal | symptom",
  "uid": "string",
  "firestoreId": "string",
  "chatMessageId": "string?",
  "journalEntryId": "string?",
  "symptom": "string (symptom documents)",
  "severity": "number (1-10)?",
  "energyLevel": "number (1-10)?",
  "duration": "string?",
  "notes": "string?",
  "originalMessage": "string?",
  "mood": "string?",
  "sleep": "string?",
  "foodName": "string?",
  "imageUrl": "string?",
  "lastMealFirestoreId": "string?",
  "source": "string?",
  "provenance": "ai_extracted | user_confirmed | keyword_fallback?",
  "createdAt": "timestamp (log time)",
  "occurredAt": "timestamp?",
  "occurredAtProvenance": "string?",
  "loggedAt": "server timestamp"
}
```

Meals and symptoms are typed documents in this same collection. Chat symptom extraction is performed by the AI from the user's latest message, then parsed and validated by Chat and the shared log persister. Clear personal reports are persisted; questions, hypothetical or negated mentions, and reports about someone else are not. `originalMessage` preserves the user's text, optional details are not inferred, and deterministic IDs based on the Chat message prevent duplicate writes on retry. History reads `type == "symptom"` from this collection for Body & Symptoms.

#### Subcollection: `user_profiles/{uid}/daily_usage/{date}`
```json
{
  "dailyChatsCount": "number",
  "dailyScansCount": "number",
  "lastResetDate": "string (YYYY-MM-DD)"
}
```

#### Subcollection: `user_profiles/{uid}/swap_recommendations/{sourceHash}`

The current document stores up to four alternative cards for a normalized source-food key, along with a `contextHash`, `promptVersion`, and `updatedAt`. On the Insights tab, `GetBetterFoodSwapsUseCase` checks recent `ChatMessage.swapData`, `ChatMessage.scanData.swaps`, and `ScanResult.swaps` via `ChatRepository.getRecentMessages` to directly convert existing chat/scan `ProductSwap`s before attempting live AI generation (controlled by `GetBetterFoodSwapsUseCase.reuseChatSwaps`). Optional full swap-detail payloads are stored on the same document in a bounded `detailEnrichments` map; they are keyed by source food, alternative, request context, and prompt version. Detail entries contain the validated detail fields and cache metadata. The request profile itself is not stored in this document. See [AI Data Persistence](AI_DATA_PERSISTENCE.md) for cache misses, retries, and failure behavior.

#### Insight AI copy fields

The `rule_based_latest` document contains deterministic Insight data. Optional user-requested cross-pattern copy is saved in `aiInterpretation`; on-demand pattern detail copy is saved in `patternDetailExplanations`. These are versioned/fingerprinted enrichments on the same document, not AI-generated replacement scores or patterns. Pattern-detail persistence currently runs asynchronously after the valid response is returned to the UI.

### 3.2 Local persistence

The checked-in Flutter application does not currently depend on `sqflite`. Firestore persistence provides the remote document cache; `shared_preferences` stores lightweight preferences, cached summaries, and outbox metadata; image bytes for pending uploads are kept in the OS temporary directory by the upload outbox.

* **Firestore cache:** chat, history, profile, usage, and insights documents.
* **`shared_preferences`:** onboarding flags, preferences, summaries, and serialized chat/outbox metadata.
* **Temporary upload directory:** pending image bytes; entries are expendable and are dropped gracefully if the OS purges them.

Application-level AI result caches are feature-specific and separate from Firestore SDK offline persistence. See [AI Data Persistence](AI_DATA_PERSISTENCE.md); a Firestore path is not a universal archive of complete model responses.

---

## 4. API Structure

### 4.1 Flutter AI client boundary

Feature code depends on the SDK-neutral `AiClient` contract:

```text
Chat / Scanner / Insights orchestration
                │
                ▼
lib/core/ai/client/ai_client.dart (AiClient)
                │ registered implementation
                ▼
lib/infrastructure/ai/ai_proxy_client.dart (AiProxyClient)
                │ Firebase ID token + quota-aware proxy request
                ▼
functions/src/ai_proxy.ts (aiProxy)
                │
                ▼
OpenAI
```

Prompt construction is centralized under `lib/core/ai/prompts/`, structured results and version constants under `lib/core/ai/protocol/`, and response gating under `lib/core/ai/validation/`. This keeps shared AI infrastructure in one boundary without moving feature-owned orchestration into `core`.

### 4.2 Cloud Functions API Endpoints

```
[Flutter App]
     │
     ├── HTTPS POST ──> [aiProxy]
     │                   ├── Verify Firebase ID Token
     │                   ├── Check Usage Counters in Firestore
     │                   └── Forward to OpenAI API (SSE Stream output)
     │
     ├── Callable ────> [mergeAnonymousAccount]
     │                   └── Atomically migrate guest Firestore records to permanent UID
     │
     └── Callable ────> [deleteAccount]
                         └── Delete Auth account + trigger cascade deletion in Storage/Firestore
```

### 4.3 External Integrations
* **OpenAI API (via `aiProxy` Cloud Function):**
  - Generates structured food analysis, vision scanning, chat responses, and personalized food swaps.
* **Pexels API (`PexelsService`):**
  - Fetches curated food swap stock photos (`PexelsPhoto`).
* **RevenueCat SDK (`purchases_flutter`):**
  - Entitlement listener syncs `isPremium` status into local `PurchaseProvider` and `user_profiles/{uid}` in Firestore.

---

## 5. Environment & Config

### Firebase Remote Config Keys

| Key | Default Value | Description |
|---|---|---|
| `openai_model` | `gpt-4o-mini` | Default model used for chat and vision analysis |
| `ai_proxy_url` | `https://[region]-[project].cloudfunctions.net/aiProxy` | HTTPS endpoint for AI Proxy |
| `is_force_update` | `false` | Forces app update prompt via Upgrader |
| `min_required_version` | `1.0.0` | Minimum supported app build version |
| `daily_free_scan_limit` | `3` | Maximum daily scans for free registered users |
| `daily_free_chat_limit` | `5` | Maximum daily chat messages for free registered users |

### Firebase Secret Manager Keys (Cloud Functions Only)
* `OPENAI_API_KEY`: Strictly isolated on backend serverless environment; never shipped to client devices.
* `REVENUECAT_SECRET_KEY`: Server secret for validating entitlement webhooks if enabled.

---

## 6. Source alignment and validation

The current source tree contains no standalone export-only compatibility files. Canonical AI imports resolve under `lib/core/ai/`, canonical Insights feed imports resolve under `lib/features/insights/presentation/widgets/insight_feed/`, and scanner mode models resolve under `lib/core/models/scans/scanner_mode.dart`.

The SDK-independent architecture check is available at `tool/check_architecture.py`; it validates package/relative imports, `part` ownership, stale moved paths, feature-domain dependency direction, and duplicate typed DI registrations. The two expected generated `firebase_options.dart` imports require a configured FlutterFire environment. Run `flutter analyze`, `flutter test`, and platform builds in a Flutter-enabled environment before release.
