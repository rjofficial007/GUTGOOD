# 📚 GutGood Documentation Index

**Status:** Current source alignment reviewed 2026-11-02
**Source of truth:** The Flutter application under `lib/`, Firebase Functions under `functions/`, and Firebase deployment files at the repository root.

Firebase initialization remains in `lib/app/bootstrap.dart`. Shared Firebase adapters live under `lib/infrastructure/firebase/`; feature repositories and orchestration remain under `lib/features/`.

This documentation describes the current GutGood product and implementation. The source tree uses semantic feature names and direct canonical imports. Standalone forwarding/deprecated compatibility files have been removed; persisted field names and schema/version values remain unchanged where they are data contracts.

---

## 📄 Product and engineering documents

| Document | Description |
|---|---|
| [1. Product Requirements](1_prd.md) | Product problem, users, feature behavior, flows, and success metrics. |
| [2. Technical Architecture](2_technical_architecture.md) | Current folder structure, dependency direction, persistence, APIs, and configuration. |
| [3. Security & Access](3_security_and_access.md) | Authentication, authorization, Firebase rules, AI proxy security, and resiliency. |
| [4. Frontend & Integration](4_frontend_and_integration.md) | Design tokens, component ownership, UI contracts, and external integrations. |
| [5. Feature Ticket List](5_feature_ticket_list.md) | Feature backlog, acceptance criteria, dependencies, and implementation status. |
| [AI Modes Overview](AI_MODES_OVERVIEW.md) | Canonical AI prompt modes, classification, validation, and scanner orchestration. |
| [AI Data Persistence](AI_DATA_PERSISTENCE.md) | Current per-feature Firestore save, cache, reuse, and regeneration behavior for AI results. |
| [AI Personalization Flow](AI_PERSONALIZATION_FLOW.md) | How profile context enters AI prompts, which flows use it, how outputs are handled, and where results are cached. |
| [Subscription Flow](SUBSCRIPTION_FLOW.md) | RevenueCat purchase and restore flow, Premium status synchronization, expiry behavior, and free AI quotas. |
| [AI Coding Workflow](AI_AGENT_WORKFLOW.md) | Standard AI coding guidelines, testing instructions, local emulator usage, and optional MCPs. |
| [App Data Specification](APP_DATA_SPECIFICATION.md) | Persisted data models, structured AI envelopes, and screen data requirements. |
| [App Models Guide](APP_MODELS_GUIDE.md) | Comprehensive guide to domain models, AI metadata, scans, notifications, and user state. |
| [App Prompts Guide](APP_PROMPTS_GUIDE.md) | Centralized guide to AI prompt modes, formatting rules, schemas, and usage rules. |
| [App Taxonomy and Reference Data](APP_TAXONOMY_AND_REFERENCE_DATA.md) | Complete catalog of goals, sensitivities, lifestyle options, cataloged symptoms, and cycle phases. |
| [Models and UI Mapping](MODELS_AND_UI_MAPPING.md) | Domain model, mock data, and presentation mapping. |
| [Firebase Setup Guide](FIREBASE_SETUP_GUIDE.md) | Firebase project, rules, secrets, Functions, and emulator setup. |
| [Server-Side Files Map](SERVER_SIDE_FILES_MAP.md) | Catalog and architecture map of all Cloud Functions, Firestore rules, and backend server-side files. |

## 📐 Architecture and review records

| Document | Description |
|---|---|
| [Architecture Refactor Report](ARCHITECTURE_REFACTOR_REPORT.md) | Detailed behavior-preserving refactor record and validation history. |
| [Application Codebase Guide](APP_CODEBASE_GUIDE.md) | Practical walkthrough of startup, architecture, DI, feature flows, persistence, notifications, and navigation. |
| [Senior Engineering Architecture Review](SENIOR_ENGINEERING_ARCHITECTURE_REVIEW.md) | Risk assessment, dependency review, scalability concerns, and follow-up plan. |

## 🎨 Visual references

| Document | Description |
|---|---|
| [GutGood Screen Gallery](GUTGOOD_SCREENS.html) | Static screen gallery covering launch, chat, insights, history, scanner, profile, and overlays. |
---

## 🧭 Current code map

```text
firebase.json                 # Firebase CLI project/deployment configuration
.firebaserc                   # Firebase project aliases
firestore.rules               # Firestore security rules
storage.rules                 # Cloud Storage security rules
functions/                    # Firebase Cloud Functions
lib/
├── app/                         # Bootstrap, grouped DI, router, theme
├── core/
│   ├── ai/                      # Shared AI client, proxy, prompts, protocol, validation
│   ├── constants/               # App constants and string catalogs
│   ├── data/                    # Shared reference data
│   ├── di/                      # GetIt handle only
│   ├── errors/                  # SDK-neutral failure types
│   ├── models/                  # Shared domain/persistence models
│   ├── router/                  # Route values and navigation ports
│   ├── scoring/                 # User, photo meal, yuka, and score bands calculation
│   ├── services/                # Shared app state, configuration, and policies
│   ├── theme/                   # Shared design tokens and extensions
│   ├── utils/                   # Pure and platform-adjacent helpers
│   └── widgets/                 # Core-only reusable widgets
├── infrastructure/
│   ├── ai/                      # Concrete AI proxy implementation
│   ├── firebase/                # Shared Firebase adapters and Firestore services
│   │   └── firestore/
│   ├── payments/                # RevenueCat purchase adapter
│   └── platform/                # Device, connectivity, app, and platform adapters
└── features/
    ├── auth/
    ├── chat/
    ├── history/
    ├── insights/                # application, data, domain, presentation
    ├── onboarding/
    ├── product_details/
    ├── profile/
    └── scanner/
```

### AI boundary

- Contract: `lib/core/ai/client/ai_client.dart`
- Proxy implementation: `lib/infrastructure/ai/ai_proxy_client.dart`
- Shared protocol, prompts, and validation: `lib/core/ai/`
- Prompt catalog and schemas: `lib/core/ai/prompts/`
- Structured result and constants: `lib/core/ai/protocol/`
- Response validation: `lib/core/ai/validation/`
- Feature orchestration: Chat, Scanner, and Insights under `lib/features/`

### Insights naming

The active Insights presentation uses semantic names:

- `lib/features/insights/presentation/widgets/insight_feed/`
- `InsightsFeed`
- `InsightFeedDerivations`
- `lib/core/models/insights/insight_blocks.dart`
- `lib/features/insights/application/usecases/`

Terms such as `v2` that remain in persisted schemas, API versions, or migration documentation are contract terminology, not source-folder names.

---

## 🧪 Validation

Run `flutter analyze`, `flutter test`, and a platform build in a configured Flutter environment. The architecture-check script referenced by older documentation is not present in this repository.
