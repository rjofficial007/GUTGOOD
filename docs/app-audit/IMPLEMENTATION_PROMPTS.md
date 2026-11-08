# Implementation Prompts (Drafts Pending Approval)

> **Current persistence reference (2026-11-02):** Before implementing prompt, model, cache, or Firestore changes, inspect [AI Data Persistence](../AI_DATA_PERSISTENCE.md) and verify the current source path. AI response persistence is feature-specific; a successful response does not mean its full payload was saved.

These are task-specific prompts grounded in the audit. No improvement has been approved or implemented by this audit. Each prompt is an independent task; do not combine them into a broad rewrite. Resolve its stated **Needs Clarification** item before changing behavior.

## Prompt 1 — Prepare AI entitlement and usage policy for production

### Task

Prepare production AI proxy entitlement and quota enforcement so a modified client cannot grant premium, select a larger quota bucket, or mint fresh quota periods through an arbitrary timezone. The user confirmed that the premium status override is intentional for subscription-free checks during the current development phase. Preserve that development workflow; do not implement this prompt until production hardening is approved and the product policy decisions below are resolved.

### Current implementation

`firestore.rules` permits an owner to update `isPremium` and `subscriptionStatus`. `functions/src/usage.ts:isPremiumUser()` trusts those profile fields, while `functions/src/ai_proxy.ts` accepts `usageType` and `timezoneOffset` from the request. `system` is accepted for any request and has a larger count than chat/scan. `config.ts` carries token limits, but `usage.ts` records tokens without gating. Usage increments are transactional and idempotent; keep those properties. The profile's debug switch is currently rendered without a `kDebugMode` guard, and the service guard is commented out, so verify release isolation before launch.

### Required changes

- Preserve the subscription-free debug override in development. For a production release, gate/remove the debug control from release builds and select a server-verifiable premium source; keep any client mirror display-only.
- Bind each proxy operation to a server-owned meter type; reject impossible mode/payload combinations.
- Derive a safe quota date or clamp/validate timezone offset to the approved supported range.
- Enforce an approved request/token ceiling, or remove/document a token ceiling only after explicit product decision.
- Preserve idempotency, upstream failure refunds, model allowlisting, streaming contract, and quota error shape unless a compatibility change is approved.

### Files and dependencies

Likely `firestore.rules`, `functions/src/usage.ts`, `functions/src/ai_proxy.ts`, `functions/src/config.ts`, `lib/infrastructure/ai/ai_proxy_client.dart`, usage/paywall mappings, and new Functions/rules tests. Read `docs/FIREBASE_SETUP_GUIDE.md` and use Firebase emulators.

### Constraints

**Needs Clarification:** exact registered/guest counts and periods; production entitlement source; token ceiling; handling of delayed/revoked entitlement; release timeline for the existing development override. Do not choose these silently. Do not change the current development override without approval. Do not call OpenAI or deploy during tests. Preserve stored usage fields until a migration is approved.

### Edge cases

Forged premium booleans/status; unknown entitlement; purchase restore/downgrade; client sends `system` for chat/image request; missing/NaN/string/±14h/out-of-range offsets; concurrent requests at quota boundary; duplicate idempotency key; upstream failure/refund; usage-store outage.

### Acceptance criteria

- Development premium testing remains available as currently intended.
- Before public/paid release, no client-writable value alone grants premium or chooses a privileged quota, and release UI excludes the debug override.
- Every request is charged to one server-approved bucket and date policy.
- Token policy exactly matches the approved contract.
- Atomic increment, retry dedupe, and refund semantics remain covered.
- Rules/Functions tests prove forgery and boundary cases against emulators.

### Verification

Run the focused Functions tests, Firestore rules emulator suite, client usage tests, `npm run build`, relevant Flutter tests, and analyzer. Confirm no test writes to production.

### Completion report

Report authority source, quota semantics, migration/rollout flags, exact checks and results, and any open entitlement/race risks.

## Prompt 2 — Protect email delivery paths

### Task

Prevent the pre-login magic-link callable and profile-triggered welcome email from being used to send uncontrolled or unsafe messages.

### Current implementation

`functions/src/auth.ts:14-47` accepts an email on a public callable and sends through configured SMTP without App Check or per-destination/source throttling. `functions/src/lifecycle.ts:60-99` trusts client-writable profile email/name/send flags. `functions/src/email.ts` interpolates `displayName` into HTML without escaping. Owner profile rules currently permit those fields.

### Required changes

- Add a server-side rate limit and abuse signal for magic-link requests; enforce App Check if compatible with the supported client flow.
- Normalize/validate email and use a generic response that does not disclose account existence.
- Use Firebase Admin Auth as the welcome-email recipient source; escape display text and move send-once state to a server-controlled field/rule.
- Redact raw addresses from logs and preserve delivery observability without PII.

### Files and dependencies

Likely `functions/src/auth.ts`, `functions/src/lifecycle.ts`, `functions/src/email.ts`, `firestore.rules`, Firebase callable configuration, and Functions/emulator tests.

### Constraints

Preserve working email-link login and legitimate new-account welcome behavior. Do not log secrets, email addresses, links, or tokens. Do not contact real recipients; tests must use fakes/emulator configuration.

### Edge cases

Malformed/oversized inputs; repeated requests to one address; many addresses from one source; App Check absent/invalid; new vs existing account; verified vs unverified auth email; profile update/delete/recreate; SMTP failure/retry; malicious HTML in display name.

### Acceptance criteria

- Rate limits are enforced server-side and testable.
- Client cannot steer the recipient or reset server send-once state.
- Rendered HTML escapes untrusted names.
- Logs omit raw email and magic links.
- Existing successful login/welcome flow remains functional.

### Verification

Run Functions unit tests, callable/email tests with fake mail transport, Firestore emulator tests, and `npm run build`. No production SMTP or Firebase writes.

### Completion report

Summarize limits, App Check rollout, recipient source, redaction, check results, and delivery risks.

## Prompt 3 — Make History pagination complete and failures visible

### Task

Ensure product scan history fills requested pages from the unified scan collection and distinguishes Firestore failure from a genuinely empty list.

### Current implementation

`HistoryFirestoreServiceImpl.getScanHistory()` queries newest-first, fetches `limit * 2`, then filters with `ScanResult.isLoggableProduct`. `HistoryNotifier` uses page size 20 and treats fewer than 20 results as “no more”. Label/menu rows share the collection, so a dense mixed page can hide later product rows. Repository methods often return `[]` on read failure; the notifier then replaces existing data as if it were empty.

### Required changes

- Keep the current product inclusion predicate and ordering for legacy documents.
- Fetch/cursor through as many raw pages as needed to fill the requested product page or prove exhaustion; avoid duplicates and skipped records.
- Add a typed load failure state and retry path; preserve prior rows on refresh error.
- Keep label/menu history queries and unified timeline behavior unchanged.

### Files and dependencies

Likely `history_firestore_impl.dart`, History service/repository contracts, `HistoryNotifier`, History screens/widgets, and tests under `test/features/history/` and `test/infrastructure/firebase/`.

### Constraints

Do not change Firestore schema or backfill fields in this task. Do not turn permission/network errors into empty data. Do not change route or persisted field names.

### Edge cases

0 products; 20 products; more than 50% excluded records; malformed legacy record; duplicate timestamps; cursor ties; offline cached page; permission denied; account change while a page is in flight; refresh after previous successful rows.

### Acceptance criteria

- A page fills to 20 products when at least 20 exist after the cursor.
- Ordering remains newest-first and no item is repeated or skipped across pages.
- Error state is distinct from empty state, and previous rows remain available after a failed refresh.
- Label/menu and unified timeline behavior remains intact.

### Verification

Add deterministic fake Firestore/repository tests for mixed pages, cursor boundaries, error-vs-empty, and account switch; run focused History tests and `flutter analyze`.

### Completion report

Describe query iteration/cursor semantics, compatibility behavior, checks/results, and any read-amplification tradeoff.

## Prompt 4 — Restore Android hit targets in Insights history

### Task

Make Insights Bento history search, sort chips, and segmented tabs meet the documented 44×44 dp minimum on Material/Android while preserving their compact visual appearance and semantics.

### Current implementation

The Cupertino branch wraps these controls in 44×44 constraints. The Material branch returns the icon/text visual directly inside `GestureDetector`, below the shared rule in `docs/4_frontend_and_integration.md:163-164`.

### Required changes

- Expand actual actionable render bounds to at least 44×44 dp on Material/Android.
- Preserve spacing, colors, selected state, scrolling, labels, tap callbacks, dark theme, and text scaling.
- Correct any existing test finder that measures an arbitrary ancestor; ensure every `SemanticsHandle` is disposed.

### Files and dependencies

Likely `lib/features/insights/presentation/widgets/bento/insight_bento_history.dart`, `bento_segmented_tabs.dart`, and `test/features/insights/bento_insights_test.dart`.

### Constraints

Do not redesign the Insights surface or alter iOS behavior. No new dependency. Do not weaken/remove accessibility assertions to make tests pass.

### Edge cases

Narrow screen, long labels, larger text, horizontal scroll, selected/unselected, light/dark, Android/iOS, semantics tap and focus order.

### Acceptance criteria

- Measured actionable targets are at least 44×44 dp on both platform branches.
- Visible chip dimensions and layout remain compact and no horizontal overflow is introduced.
- Each control exposes one labeled semantic action and remains operable.

### Verification

Run focused Insights widget tests for both platforms, responsive/text-scale checks, and `flutter analyze`. Report any unrelated baseline failures separately.

### Completion report

List target sizes, tests/checks and results, and any remaining platform/manual verification.

## Prompt 5 — Triage the current Flutter test baseline

### Task

Triage the 57 failures from the audited `flutter test --no-pub` run and restore a trustworthy, passing test baseline without hiding product defects.

### Current implementation

The audit observed 528 passing and 57 failing tests. Visible examples include prompt/narrative expectation mismatches, responsive scaling, absent expected Insights text/cached swap content, accessibility target assertions, and semantics/debug-variable teardown failures. The complete failure-name output was truncated; do not infer all failures from these examples.

### Required changes

- Re-run tests in an environment where Flutter can access its SDK cache and capture the complete failure list.
- For each failure, compare the current implementation and the test contract. Fix product code where behavior is wrong; update a stale assertion only when the accepted behavior changed and is documented.
- Fix test teardown so semantics handles/platform overrides are always restored, even when assertions fail.
- Keep accessibility and edge-case assertions meaningful; do not skip broad test groups or convert errors into passing expectations.

### Files and dependencies

Failing `test/**` files and their corresponding implementation only; Flutter SDK/cache access is a prerequisite for a repeatable full run.

### Constraints

Do not add a test framework/dependency. Do not make network requests or hit production services. Separate pre-existing failures from any new regression.

### Edge cases

Tests that fail before teardown; test-only network calls; platform override leakage; semantics finder selects wrong ancestor; async widget futures; dynamic text/layout differences.

### Acceptance criteria

- A captured failure inventory covers the complete run.
- Each failure is fixed in app code or its stale test expectation is justified by a documented accepted contract.
- Full `flutter test --no-pub` passes and `flutter analyze --no-pub` has no issues.
- Focused tests remain deterministic and use fakes/fixtures.

### Verification

Run the full and focused Flutter suites in the configured environment, analyzer, and `git diff --check`; include exact counts/commands.

### Completion report

Summarize the failure categories, fixes, full-suite counts, analyzer output, and remaining SDK/device limits.

## Prompt 6 — Confirm recent reauthentication for permanent deletion

### Task

After product approval, ensure account deletion requires the agreed freshness/confirmation policy and that the app reports asynchronous cleanup truthfully.

### Current implementation

`deleteAccount` accepts any authenticated callable context and deletes the Auth user via Admin SDK. `onUserDeleted` then recursively deletes Firestore and Storage data asynchronously with retry behavior. The client repository starts this call; it does not synchronously complete all cleanup.

### Required changes

- Implement the approved recent-login/reauth proof without weakening ownership checks.
- Preserve idempotent cleanup and ensure retry does not strand partial data.
- Show a truthful deleting/completed/error state; never claim the Firestore/Storage cascade completed before confirmation from the backend if the flow exposes that distinction.

### Files and dependencies

Likely Auth provider/repository, `functions/src/auth.ts`, `functions/src/lifecycle.ts`, and Auth/Functions tests.

### Constraints

**Needs Clarification:** recent-auth policy, providers that require reauth, and deletion-completion UI. Do not invent confirmation copy or block legitimate App Store deletion access.

### Edge cases

Expired/stale ID token, reauth cancellation/failure, anonymous account, repeated delete call, network loss after Auth deletion, Firestore failure, Storage failure, login attempt while purge is pending.

### Acceptance criteria

- Only an account owner with the approved freshness proof can start deletion.
- A retry is safe; cleanup does not expose or preserve sensitive data without an observable failure state.
- UI copy reflects asynchronous completion accurately.

### Verification

Run Auth/Functions unit tests and local emulator tests for deletion plus failure/retry. Do not delete real accounts or deploy.

### Completion report

Report policy implemented, provider coverage, cleanup retry semantics, checks/results, and any remaining privacy risk.
