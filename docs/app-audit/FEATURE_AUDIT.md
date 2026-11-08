# Feature Audit

**Status vocabulary:** “Implemented in source” means a code path exists; it does not claim production behavior was exercised end to end. “Partial” identifies a bounded implementation or an unresolved contract. “Planned” is reserved for documented work not found in source.

## Existing feature inventory

| Feature | Status | User entry points and flow | Notes / evidence |
|---|---|---|---|
| Authentication and account lifecycle | Implemented in source; security hardening partial | Welcome/login → Firebase Auth (anonymous, email, Google, Apple) → profile/onboarding → optional account linking/merge; profile also exposes deletion | `features/auth/`, `functions/src/auth.ts`, `merge.ts`, `lifecycle.ts`; auth repository tests exist. Magic-link/email trust issues are in `LOGIC_AND_SECURITY_AUDIT.md`. |
| Onboarding and personalization | Implemented in source | Onboarding collects profile goals and health context; profile screens update goals, sensitivities, lifestyle, and optional cycle phase | `features/onboarding/`, `features/profile/`; cycle onboarding widget test exists. Exact supported age/jurisdiction and health-claim policy are not specified. |
| AI chat and passive logging | Implemented in source; offline is partial | Chat screen → optimistic message/attachment state → streamed AI response → structured tag processing and persistence to chat/journal/scan data | `features/chat/`, `core/ai/`, `infrastructure/ai/`; tests cover send/history/outbox/tag/persistence paths. Remote generation requires network and Firebase auth. |
| Hybrid scanner | Implemented in source | Scanner shell → barcode/OFF lookup or photo mode for meal, label, menu, and vision analysis → deterministic score → persisted scan and product details | `features/scanner/`, `features/product_details/`, `infrastructure/open_food_facts/`; scanner/cache/score regression tests exist. AI analysis is online-only. |
| Insights and Gut Score | Implemented in source; specification has drift | Main shell → deterministic client-side score/pattern generation and Bento feed; detail/history views; separate user-triggered AI interpretation for qualifying cross-pattern context | `features/insights/`; current code guide says this refreshes while the app is active and is not a daily AI synthesis. This differs from older PRD language about a new AI insight and a 14-day window. Clarify the product contract. |
| Food swaps | Implemented in source | Scan/chat/Insights → alternatives and details; user-scoped swap recommendations and on-demand detail enrichments can be cached in Firestore | Both layers share `user_profiles/{uid}/swap_recommendations/{sourceHash}`. Cache matching uses request context and prompt versions. Save failures do not discard valid display data; later opens can regenerate. See `docs/AI_DATA_PERSISTENCE.md`. |
| History, journal, and saved foods | Implemented in source; error and pagination behavior needs work | History shell → product scans, labels, menus, meal/symptom timeline; user can save products and open detail screens | `features/history/`, `features/logs/`; repository mixes types in `scan_history` and filters product history in memory. Failures can collapse to empty lists. |
| Profile, reminders, theme, and notification preferences | Implemented in source | Profile branch → goals, sensitivities, lifestyle, cycle phase, reminders, theme, account controls | `features/profile/`, notification adapters, `ThemeNotifier`; source has light/dark themes and accessibility helpers. Device-level permission behavior needs simulator/manual verification. |
| Premium/paywall | UI and client purchase flow implemented; debug override intentionally supports subscription-free development checks; server authority is client-trusted | Profile/paywall → RevenueCat customer/entitlement state → profile mirror and usage UI; profile also exposes a debug premium switch | `features/auth/`, `infrastructure/payments/`, `features/profile/`; proxy trusts the client-writable mirror. This is accepted for the current development phase, with release-build isolation and production entitlement policy still to decide. |
| Welcome/splash/main shell | Implemented in source | Splash and unauthenticated welcome → onboarding/auth → four-branch shell | `features/splash/`, `welcome/`, `home/`, `app/router/`. |

## Important end-to-end flows

### Chat

1. The composer creates/updates optimistic user state and handles attachments.
2. `SendMessageStreamUseCase` and `ChatRepository` call the shared `AiClient` contract.
3. `AiProxyClient` supplies a Firebase ID token and request metadata to the HTTPS `aiProxy` function.
4. The function verifies the token, meters the request, calls OpenAI, and streams the response.
5. The notifier finalizes the visible response; `PersistAiResponseUseCase` writes chat content and processes structured tags into journal/scan records.
6. Text and image outboxes preserve selected offline work for a later retry; remote AI generation itself is not offline.

### Scanner

1. The scanner screen/controller acquires camera permission and reads a barcode or image.
2. Barcode lookup uses Open Food Facts/cache; vision modes use the shared AI proxy.
3. Structured data is validated and mapped to scan models; barcode score is derived by `ScannerScoreService` from product facts.
4. The repository persists scan history and related image links; route state opens the product/detail result.

### Insights

1. The app requests refresh on supported profile/log events, screen entry, and resume.
2. `GenerateInsightUseCase` loads recent scans and journal records, runs deterministic pattern/scoring services, and builds the feed snapshot.
3. The snapshot is persisted under the user's Insights path; a distinct user action may request prose about already-derived cross-area patterns.
4. A server-side periodic/background refresh is not established by the reviewed source guide; the user-visible refresh can wait until the app becomes active.

## Planned vs. not established

The feature ticket list remains the acceptance baseline, but the presence of a ticket or screen is not proof that its acceptance criteria are all satisfied. Source exists for the major ticket epics: account migration/social auth, scanner modes, streaming chat/tag extraction/outboxes, Insights, paywall, and account deletion. The security and reliability findings show that “implemented” does not mean production-hardened.

Documented metrics (30-day retention, scan resolution, first-token latency, score change, and paywall conversion) are targets. This audit did not verify that each target is fully instrumented and reported. No additional product feature is inferred from the code. See **Needs Clarification** in `MASTER_DEVELOPMENT_PROMPT.md` for unresolved policy choices.

## Incomplete or bounded behavior verified

- AI output persistence is not universal: new chat documents omit the full `analysisResult`; pattern detail copy is displayed before its Firestore save finishes; swap detail generation retries its cache write but still displays valid content if persistence fails. See `docs/AI_DATA_PERSISTENCE.md`.

- AI-backed chat/vision requires a network and authenticated Firebase session; offline queues do not synthesize AI results.
- Insights are documented as deterministic and client-refreshed, while PRD prose still describes AI-triggered insights and a 14-day engine. The active implementation and desired product semantics need one source of truth.
- Premium state is reflected into Firestore from the device and treated as an entitlement by the backend. The user confirmed this and the debug switch are intentional for the current development phase; they are not a secure production authority. The profile debug section is not currently guarded by `kDebugMode` in the inspected source, so release isolation remains a launch check.
- Main product history has a `limit * 2` query followed by in-memory filtering; a page can be short when recent results contain many excluded label/menu records.
- The history repository still implements `getMessages()` as an empty list, with no in-repo caller found. Do not change/remove the contract before checking downstream consumers.
