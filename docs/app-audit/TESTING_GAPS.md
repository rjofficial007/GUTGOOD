# Testing Gaps and Verification

## Existing automated coverage

The repository contains **97 Dart test files**: 45 under `test/core`, 46 under `test/features`, 4 under `test/infrastructure`, 1 app-theme test, and `test/widget_test.dart`. Coverage includes model serialization, pure scoring/date/validation utilities, AI prompt/protocol rules, repository/notifier behavior with mocks, widget states, semantics, reduced motion, scanner cache/readiness, and selected persistence paths.

No TypeScript `*.test.ts`/`*.spec.ts`, `integration_test/`, or Firestore/Storage rules test files were found. Existing Functions and rules behavior is therefore not protected by a checked-in automated backend suite in this checkout.

## Checks executed

| Check | Result | Evidence / limit |
|---|---|---|
| `flutter analyze --no-pub` | **Failed with one analyzer issue** | `warning • unnecessary_non_null_assertion • lib/features/history/presentation/widgets/journal_timeline_widgets.dart:254:27`; command exited 1. |
| `flutter test --no-pub` | **Failed: 528 passed, 57 failed** | Full run completed in about 4 minutes. The output included prompt/narrative expectation failures, responsive scaling, accessibility target checks, and tests ending with active `SemanticsHandle` or changed foundation debug variables. The output was truncated, so this document does not claim a complete list of all 57 names. |
| `npm run build` in `functions/` | **Passed** | TypeScript `tsc` completed successfully. |
| Firebase emulator/rules suite | **Not run** | No backend/rules test suite is checked in. No production Firebase writes or deployment were attempted. |
| iOS/Android builds, simulator/device flows | **Not run** | No native build or live-device visual verification was performed. |

A follow-up attempt to rerun Flutter tests with the JSON reporter stopped before tests started because the Flutter SDK tried to write `engine.stamp` and `engine.realm` in its read-only installation directory. The first complete test run above remains the verification result. No source files were changed during testing.

### Failure examples visible in the completed run

- `test/core/services/prompts_test.dart`: photo analysis wording and score/nutrition prose alignment expectations.
- `test/core/utils/narrative_text_test.dart`: expected replacement of model rating with final engine rating.
- `test/core/utils/responsive_test.dart`: iPhone geometry scaling independent of point-size text.
- `test/features/insights/arc_pattern_card_test.dart`: expected `HEADACHE PATTERN` text not found.
- `test/features/insights/better_swaps_screen_test.dart`: expected cached `Quinoa` item not found.
- Multiple Insights, scanner, and Product Details semantics tests reported active semantics handles at teardown; a test also selected an oversized ancestor instead of the target control for a 44 pt assertion.

These failures need triage against current source and test assumptions. Do not assume all are product regressions: some output points directly to stale text/finder expectations or test teardown. Conversely, an old test is not evidence that current behavior is correct.

| ID | Module / location | Category / severity | Evidence | Root cause | Impact | Recommendation | Complexity / dependencies | Verification |
|---|---|---|---|---|---|---|---|---|
| TEST-01 | Flutter test suite; representative failures above | Quality / High | Full run completed with 528 passing and 57 failing tests. | Failures span expectation drift, accessibility finder/teardown issues, and possible product regressions; the full failure output was truncated, so individual root causes remain unconfirmed. | The suite cannot currently provide a reliable regression signal. | Triage every failing test against current source; fix product defects or update demonstrably stale tests, keeping behavior changes separate. | Medium; no dependency. | Re-run full suite and report exact failing test names; require zero unexplained failures. |
| TEST-02 | Firebase Functions and Firestore/Storage rules | Test coverage / High | No TypeScript test files, emulator rules suite, or `integration_test/` directory found. | Backend trust-boundary behavior lacks checked-in automated regression coverage. | Quota, entitlement, email, access-control, and cleanup regressions can escape local validation. | Add focused Functions and emulator tests for the verified security/data-integrity findings before implementation. | Medium–High; emulator/test harness setup may be needed. | Run only against local emulators/fakes and prove no production endpoint is contacted. |

## Highest-value missing regression coverage

AI cache behavior needs explicit coverage for: matching versus stale context/prompt versions; avoiding an AI call on a valid Firestore cache hit; keeping valid generated UI content when a cache write fails; ensuring swap alternatives and detail enrichments coexist on the same document; the detail write retry; and the pattern-detail asynchronous-write limitation. These cases are not verified by the audit simply because cache tests exist. See `docs/AI_DATA_PERSISTENCE.md` for current code paths.

| Area | Expected inputs | Invalid/boundary cases | Failure/concurrency/recovery cases |
|---|---|---|---|
| AI quota and entitlement | Free, premium, guest, chat, scan requests at configured limits; preserve the intentional debug premium toggle during development | Development override remains usable; before production hardening, forged `isPremium`/`subscriptionStatus`, `usageType=system`, missing/invalid timezone, oversized text/history | Concurrent requests at N−1/N/N+1, retry with same idempotency key, upstream refund, usage-store outage; run against emulator or isolated Functions fakes. Before release, verify debug UI is absent and production authority tests deny forged entitlement. |
| Email flows | Valid magic-link and verified profile address | malformed/large email/name, client-supplied recipient and send flags, unescaped HTML | per-recipient throttling, App Check failure, duplicate callable, SMTP error without leaking addresses |
| Firestore/Storage rules | Owner access to own profile/subcollections and valid images | other UID, absent parent profile, invalid MIME, >5 MB, client write to usage/counters/merge markers | profile field allowlist and server-only fields; emulator rules tests |
| Account merge/deletion | Normal guest-to-permanent migration and user-requested delete | empty/missing source, wrong source account, mismatched target IDs | partial batch failure, retries/idempotency, concurrent target write, Storage cleanup retry, deletion completion UX |
| Chat/offline outbox | One user message and one final assistant response; image upload recovery | empty/invalid attachment, expired temporary file, account switch | stream disconnect, duplicate retry, app restart, sign-out during upload, one persisted final response |
| Scanner and score | Barcode ground truth, photo structured fields, no-data case | malformed barcode/model fields, low confidence with returned detail | OFF failure → AI fallback, permission denied/granted later, rapid repeat scan, persistence failure without losing result |
| History/Insights | Mixed product/label/menu history and linked meal records | legacy document missing source, corrupt cached JSON, empty logs | query pages with >50% filtered records, Firestore offline/permission error vs true empty, account switch during refresh, simultaneous scan refresh |
| UI accessibility | Android/iOS controls, light/dark, ordinary and 200% text scale | narrow width, long translated/user text, keyboard/safe inset | loading/error/empty states, semantics actions, reduced motion, camera permission recovery |

## Manual release checks still required

- Run the full test suite to zero failures after triage, then rerun analyzer.
- Run Firestore/Storage rule tests and Functions quota/email/account-lifecycle tests against local emulators only.
- Confirm emulator routing before any write test; do not let a test silently reach production.
- Build and manually verify Android and iOS on supported OS versions, including camera/photo/notification permission flows, dark mode, larger text, network loss/recovery, purchase restore/cancel, account deletion, and guest merge.
- Profile startup, scan-save latency, history read amplification, and AI latency/cost using agreed targets rather than estimates.
