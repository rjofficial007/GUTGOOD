# Project Overview

**Audit date:** 2026-10-13
**Scope:** checked-in Flutter client, Firebase Functions, security rules, project docs, and tests. This is a source audit; no production Firebase project, user data, or credentials were accessed.

## Executive view

GutGood is a Flutter mobile application for gut-health journaling, food scanning, AI chat, and insights. It uses Firebase Authentication, Firestore, Storage, Cloud Functions, Firebase Messaging, Remote Config, Analytics, and Crashlytics. OpenAI calls go through an authenticated HTTPS Cloud Function; Open Food Facts supplies barcode product data; RevenueCat supplies purchase state.

The source uses a feature-first, Clean Architecture-inspired layout. Provider/`ChangeNotifier` owns UI state, GetIt composes dependencies, GoRouter owns navigation, feature repositories coordinate feature data, and `lib/infrastructure/` contains concrete integrations. This is a workable existing architecture; the evidence does not justify a rewrite.

## Runtime architecture map

```mermaid
flowchart TD
  Main[main.dart] --> Boot[AppBootstrap]
  Boot --> Firebase[Firebase initialization]
  Boot --> DI[GetIt registration in app/di]
  Boot --> App[GutGoodApp / MultiProvider]
  App --> Router[GoRouter / StatefulShellRoute]
  Router --> Screens[Feature screens and widgets]
  Screens --> State[Provider ChangeNotifiers]
  State --> UseCases[Feature workflows and policies]
  UseCases --> Repos[Feature repositories]
  Repos --> Infra[Firebase, AI, OFF, RevenueCat, platform adapters]
  Infra --> Services[Firebase / OpenAI proxy / Open Food Facts / RevenueCat]
```

### Startup and composition

`lib/main.dart` initializes Flutter and calls `AppBootstrap.initialize()`. `lib/app/bootstrap.dart` initializes Firebase, registers app services, installs Crashlytics and FCM handlers, loads device/app metadata, and locks orientation to portrait. `lib/app/app.dart` creates the app-wide `MultiProvider`, theme, lifecycle listeners, offline banner, and verification overlay. `lib/app/router/app_router.dart` owns auth/onboarding redirects and the route tree.

The composition root is `lib/app/di/`; its modules register core SDKs, AI, Firebase, platform and external adapters, feature repositories/providers, and use cases. The app uses `provider` + `ChangeNotifier` for state and `get_it` for construction/lifetimes.

### Layers and inventory

| Area | Responsibility | Evidence |
|---|---|---|
| `lib/app/` | Bootstrap, dependency composition, GoRouter, app theme | `main.dart`, `app/bootstrap.dart`, `app/di/`, `app/router/` |
| `lib/core/` | Shared AI contracts/prompts/validation, models, tokens, utilities, widgets | `core/ai/`, `core/models/`, `core/theme/`, `core/widgets/` |
| `lib/features/` | Auth, Chat, History, Home, Insights, Logs, Onboarding, Product Details, Profile, Scanner, Splash, Welcome | 233 files across 12 feature directories (includes one `.DS_Store`) |
| `lib/infrastructure/` | AI proxy client, Firebase/Firestore, Open Food Facts, RevenueCat, platform adapters | `infrastructure/` |
| `functions/src/` | AI proxy, auth, usage, account merge/deletion lifecycle, counters/triggers, food images/email | 11 TypeScript files |
| `test/` | Dart unit and widget tests | 97 `*_test.dart` files |

Feature-file counts: Auth 13; Chat 28; History 11; Home 1; Insights 87; Logs 3; Onboarding 4; Product Details 36; Profile 16; Scanner 31; Splash 1; Welcome 1.

### State and navigation

The app exposes long-lived notifiers for theme, auth, profile, usage, chat history/composer, insights, scanner, purchases, history, and saved foods. GoRouter uses a stateful shell with Chat, Insights, History, and Profile branches, plus root-level scanner overlays and detail routes. Auth and profile state drive redirects; route arguments use typed codecs where present.

### Data and integration boundaries

Primary remote data is under `user_profiles/{uid}`. Security rules define user-owned subcollections for `chat_history`, `scan_history`, `journal_logs`, `food_images`, `saved_foods`, `insights`, `swap_recommendations`, `gut_scores`, `daily_usage`, `pattern_data`, `counters`, `health_alerts`, and `merges`. The field contracts and model mapping are documented in `docs/APP_DATA_SPECIFICATION.md` and `docs/MODELS_AND_UI_MAPPING.md`.

The current per-feature behavior for AI response fields, Firestore caches, and regeneration is documented in [`docs/AI_DATA_PERSISTENCE.md`](../AI_DATA_PERSISTENCE.md). A chat document does not store the full AI analysis envelope, and swap recommendation/detail caches share a user-scoped source-food document.

Chat follows `ChatScreen → ChatComposerNotifier → SendMessageStreamUseCase/ChatRepository → AiClient → AiProxyClient → aiProxy → OpenAI`, then passes structured tags through persistence and presentation. Scanner uses `ScannerNotifier → ScannerRepository → Open Food Facts and/or AiClient → deterministic ScannerScoreService → scan history/details`. Insights uses a client-side deterministic generation path over journal and scan data, with optional user-requested AI interpretation.

Local persistence uses Firestore's cache, SharedPreferences for light metadata/outbox state, and temporary files for pending image uploads. There is no `sqflite` dependency. Offline support is bounded: chat and image outboxes plus cached barcode data do not make remote AI analysis available offline.

### Stack, platforms, and build configuration

- Flutter/Dart SDK constraint: Dart `^3.11.0` (`pubspec.yaml`).
- Navigation/state/DI: GoRouter `^18.0.2`, Provider `^6.1.5+1`, GetIt `^9.3.0`.
- Backend: Firebase Flutter packages; Cloud Functions use Node 22, TypeScript, and Firebase Admin/Functions SDKs.
- AI/data/payments: OpenAI through `aiProxy`, Open Food Facts, RevenueCat.
- Native projects are present for Android and iOS. No Flutter `web/`, desktop platform source, or `integration_test/` directory was found. `firebase.json` also configures Hosting for `public/`; that folder contains `index.html`.
- The FlutterFire-generated `lib/firebase_options.dart` exists locally but is not tracked. Firebase emulator use is documented via `USE_FIREBASE_EMULATOR`; there are no separately named Flutter product flavors in the inspected app build files.
- TypeScript compilation is `npm run build` in `functions/`. Dart code generation packages such as `build_runner`, `freezed`, and `json_serializable` are not declared. FlutterFire options are generated during developer setup.

## Coverage and limits

I inventoried the project tree and reviewed the current architecture/product/security/UI/data docs. Deep source tracing covered startup/routing, the AI request/quota boundary, Firestore/Storage rules, Auth/email/lifecycle functions, chat and scanner boundaries, Insights refresh, history pagination, design tokens, and representative screens/tests. This was risk-based inspection, not a line-by-line review of all 72k Dart and 2.4k Functions source lines. No simulator/device session or deployed backend was exercised; the browser policy did not allow opening the local `file:` screen gallery. See the other audit documents for exact verification results and remaining coverage limits.
