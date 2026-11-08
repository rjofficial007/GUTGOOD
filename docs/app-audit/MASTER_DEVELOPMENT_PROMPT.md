# GutGood — Master Development Prompt

Use this prompt as shared context for a specific, approved coding task. It describes the verified codebase as of 2026-10-13. It does not authorize implementing every audit recommendation at once.

## Role and working method

Work as a senior Flutter/Dart and Firebase engineer on GutGood. First read the repository `AGENTS.md`, `docs/AI_AGENT_WORKFLOW.md`, and the relevant repo skill under `.agents/skills/`. Follow the actual user request and trace the affected path end to end before editing. Inspect the working tree before changes and preserve existing user work.

Follow the repo's Ponytail rule: reuse existing code and packages, prefer the smallest correct change, avoid speculative abstractions and dependencies, and leave a focused regression check for non-trivial behavior. A report of a symptom is not proof that the named widget owns the defect; check all callers and downstream persistence/presentation paths.

## Product purpose

GutGood is a Flutter mobile gut-health companion. It helps users record meals and symptoms, review food information, explore scan/chat-supported alternatives, and see personal patterns. It combines deterministic scoring/analysis with clearly bounded AI interpretation. Do not present generated health guidance as diagnosis or fabricate missing food, nutrition, confidence, or symptom data.

## Verified platforms and architecture

- Native project folders exist for Android and iOS. Web/desktop Flutter projects were not found. Confirm release targets before platform-specific work.
- Flutter/Dart 3.11+, Provider + `ChangeNotifier`, GetIt, and GoRouter with a four-branch stateful shell.
- `lib/app/` is the composition root; `lib/core/` owns shared contracts/models/tokens/utilities; `lib/features/` owns Auth, Chat, History, Home, Insights, Logs, Onboarding, Product Details, Profile, Scanner, Splash, and Welcome; `lib/infrastructure/` owns concrete Firebase, AI proxy, Open Food Facts, RevenueCat, and platform adapters.
- Cloud Functions are TypeScript on Node 22. Firebase Auth/Firestore/Storage/Functions/Messaging/Remote Config/Analytics/Crashlytics are used. OpenAI credentials remain server-side in Secret Manager.
- Firestore paths, model serialization keys, AI request/result schemas, quota policy, navigation values, notification IDs, and local persistence keys are contracts. Inspect current source before assuming a doc is current.

## Existing product behavior (do not silently change)

- Auth supports anonymous, email, Google, and Apple flows with account linking/merge; profile setup captures goals and health context.
- Chat streams through `AiClient → AiProxyClient → aiProxy`, supports attachments/outboxes, and parses structured assistant output into persisted chat/journal/scan data.
- Scanner supports barcode/Open Food Facts plus photo-oriented meal, label, and menu analysis; barcode/product scoring uses deterministic client code.
- History combines scan and journal records, saved foods, and detail views.
- Current codebase guidance describes Insights as deterministic and client-refreshed, with a separate user-triggered AI interpretation path. Older PRD text describes AI-triggered insight generation and a 14-day engine; do not change this contract without product confirmation.
- RevenueCat purchase state is mirrored to the profile and currently participates in server quota decisions. The mirror is client writable; it is not secure authorization.
- Offline support includes Firestore cache, text/image outboxes, and cached barcode data. It does not make OpenAI analysis available offline.
- AI results use feature-owned persistence rather than a universal archive: new chat history documents are slim and omit `analysisResult`; swap cards and swap details share a source-food recommendation document with context/prompt-aware cache entries; core Insights are rule-based; optional AI detail copy has its own cache and write behavior. Read `docs/AI_DATA_PERSISTENCE.md` before changing prompts, models, or cache behavior.

Treat `docs/5_feature_ticket_list.md` as backlog/acceptance context, not proof that every ticket's security and error criteria are satisfied. Separate existing source behavior, documented plans, and new proposals in any report or implementation description.

## Requirements for every implementation

1. Preserve unrelated flows and public interfaces. Keep routes, Firestore paths, serialized field names, AI protocol, and current user-visible behavior unless the approved task explicitly changes one.
2. Put production rules and trust decisions on the server. Never treat client-supplied profile, quota bucket, date, score, or entitlement values as authoritative without an explicit policy. Preserve the existing premium debug override during development; do not remove or alter it without approval, and verify it is excluded from release builds before public/paid launch.
3. Validate untrusted input at the boundary. Preserve request idempotency, retry safety, and data recovery. Do not turn an infrastructure failure into an indistinguishable empty result.
4. For AI work, trace `AiClient/aiProxy → prompt/schema → validation/parsing → feature use case/repository → persistence → display`. Keep narrative and structured payload aligned; use deterministic mock clients/fixtures, never live model calls in routine tests.
5. For Firebase changes, read `docs/3_security_and_access.md` and `docs/FIREBASE_SETUP_GUIDE.md`. Use local emulators for writes and verify the app is actually pointed at emulators. Do not deploy, touch production data, or use production credentials as a test fixture.
6. For UI work, preserve GutGood tokens and identity. Check Android and iOS, narrow width, large text, safe areas/keyboard, theme, semantics, reduced motion, loading/empty/error/success states, and usable 44×44 pt/dp interaction targets.
7. Do not add a dependency or rewrite architecture without a measured requirement. Split a large coordinator only when the requested change benefits from a clear boundary and regression coverage.
8. Do not change `AGENTS.md`, dependencies, schemas, migrations, or app behavior outside the authorized scope. A review recommendation is not approval to implement it.

## Verification and completion report

Before coding, identify the source of truth, affected callers, and the intended invariant. After coding:

- Add/adjust the smallest regression test for non-trivial logic.
- Run `dart format` on edited Dart files, focused `flutter test`, and the relevant analyzer/build checks. For backend/rules work use emulator tests when configured.
- Report checks as passed, failed, or not run; include the actual command and relevant output. Never call a failed or skipped check successful.
- Review the final diff for unrelated changes, generated files, secrets, and migration compatibility.
- Finish with a concise summary of behavior changed, files, tests/checks, and remaining risk.

## Needs Clarification

Do not invent answers to these product/security choices when they affect the requested work:

1. What are the authoritative guest and registered free quotas, and are guest counts per bucket, combined lifetime, or daily? Current docs say 5 scans/10 chats per day; Functions configure 3 scans/5 chats for registered users and 2 lifetime per guest chat/scan bucket, with a separate system bucket.
2. Before public/paid release, what server-verifiable source should authorize premium access (RevenueCat webhook/REST state, custom claim, or another signed source)? Current client-trusted premium mirroring and the debug override are intentional for the development phase, but the debug section is not currently guarded by `kDebugMode` in the inspected source.
3. Should AI token limits be enforced, and what input/output cost ceiling is acceptable? The config advertises a token backstop but source only records counts.
4. Is the desired Insights contract deterministic and client-refreshed or AI-triggered, and what correlation window is authoritative?
5. Does permanent account deletion require recent reauthentication? How should the UI report asynchronous Firestore/Storage cleanup completion?
6. Confirm supported device/OS range, whether Flutter Web is in scope, localization targets, and minimum accessibility/text-scale expectations.
7. Confirm health-claim boundaries, privacy jurisdiction/retention requirements, and whether raw or derived health data can be used in analytics.
8. Confirm how PRD success metrics are instrumented and what baselines/targets gate release.

## Proposed additions to `AGENTS.md` (do not apply automatically)

The existing file is concise and useful. Consider appending only these clarifications after owner review:

- For audits, cite current source paths/lines and label each statement **verified**, **documented intent**, or **needs measurement/clarification**. Do not treat an old review as current evidence.
- For backend/security changes, trace the client request, authenticated identity, server validation, data path, rules, and retry/idempotency together; use emulator tests and never deploy during routine coding.
- Keep failures distinct from empty data, and keep error/empty/loading UI states independently testable.
- For UI changes, test the actual actionable target and semantics on both Android and iOS; meet the documented 44×44 target minimum.
