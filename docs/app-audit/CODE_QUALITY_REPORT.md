# Code Quality Report

> **Historical review note (2026-11-02):** AI-response cache behavior was checked after this audit. Swap-detail writes await a retry; pattern-detail copy is shown before its cache write completes. See [AI Data Persistence](../AI_DATA_PERSISTENCE.md). This note supplements, but does not re-date, the code-quality findings below.

## Assessment

The codebase has a clear feature-first structure, shared AI contracts, explicit repositories/use cases in the core flows, and a composition root separated from `main.dart`. The project has useful lints, deterministic scoring, tests for many pure rules and widgets, and targeted outbox/lifecycle handling. A broad architecture rewrite or new state-management dependency is not justified by this audit.

The main quality risks are cross-layer error ambiguity, a few stale/empty contracts, and large coordinators. These are incremental maintenance issues; prioritize the verified trust-boundary and user-visible defects first.

## Findings

| ID | Module / location | Category / severity | Evidence and root cause | Impact | Recommendation | Complexity / dependencies | Verification |
|---|---|---|---|---|---|---|---|
| CQ-01 | History: `lib/infrastructure/firebase/firestore/history_firestore_impl.dart:269-274`, `features/history/presentation/providers/history_notifier.dart:182-198` | Reliability / Medium | `getScanHistory()` logs a Firestore failure and returns `[]` by default; the notifier then clears the existing list and treats the result as a successful empty page. There is no distinct error state on that path. | An outage/permission/query failure can look like “no history”; stale cached rows may be replaced with an empty state. | Preserve existing rows on refresh failure and expose a typed error/retry state, or propagate a typed `AppFailure` through the repository. Keep empty and failure states distinct. | Medium; requires History state/UI and repository tests. | Fake repository throws/offline; verify rows remain, error is visible, retry recovers, and genuine empty history still shows empty state. |
| CQ-02 | `features/history/data/repositories/history_repository_impl.dart:10` | Contract drift / Low | `HistoryRepositoryImpl.getMessages()` always returns `[]`; no caller was found in `lib/` or `test/`. | A future consumer can silently receive false “no messages” data. | Remove the unused API after downstream consumer review, or adapt it to the canonical chat service if the public contract must remain. | Low; check external consumers before deletion. | `rg getMessages` across repository and downstream package; contract test if retained. |
| CQ-03 | `lib/infrastructure/firebase/firestore/history_firestore_impl.dart` (793 LOC); `features/insights/presentation/providers/insights_notifier.dart` (547 LOC); `app/router/app_router.dart` (431 LOC) | Maintainability / Medium | The files combine multiple workflows/route builders and have many collaborators. This is a complexity signal, not proof of a runtime defect. | Changes have broader review and test surfaces; lifecycle and error ownership are harder to trace. | Keep behavior stable; extract a cohesive workflow or route policy only when touching it, starting with focused tests and named constructor dependencies. Avoid file-size-only rewrites. | Medium–High; no dependency change needed. | Focused tests around extracted behavior, existing public notifier/routes unchanged, full analyzer. |
| CQ-04 | Repo guidance: `AGENTS.md`, `docs/2_technical_architecture.md`, `docs/3_security_and_access.md`, and references to `docs/ACCEPTED_RISKS.md` | Documentation / Medium | Project guidance is generally strong, but the cited accepted-risk registry is absent; `docs/2_technical_architecture.md` claims `tool/check_architecture.py` exists when it does not; other documentation conflicts are listed in `LOGIC_AND_SECURITY_AUDIT.md`. | An agent may follow nonexistent tooling or interpret a known security weakness as mitigated. | Align docs to current source, keep one versioned risk register, and require file/line evidence for security/architecture claims. Do not replace the existing `AGENTS.md`; see proposed amendments in the master prompt. | Low; documentation only. | Resolve every local file/tool reference; compare documented quota, entitlement, and route claims to code. |

## Style, type safety, and lifecycle

- `analysis_options.yaml` enables strict, useful lint rules. Current analysis reported one warning: an unnecessary non-null assertion in `journal_timeline_widgets.dart:254`.
- Models are strongly typed in feature paths, but Firestore documents remain map-shaped and several boundaries use broad catches. Keep parsing validation close to the repository boundary.
- Notifiers generally cancel auth/connectivity subscriptions on disposal, and chat stream/outbox implementation is split into named parts. Review lifecycle ownership when changing singleton registrations.
- `GetIt` is organized under `lib/app/di/`, but `sl()` is still read from feature pages/providers and router code. Prefer explicit injection for new long-lived objects; migrate existing call sites only when it removes a real lifecycle/test problem.
- No new dependency or architecture migration is recommended.

## Existing engineering strengths

- AI model allowlisting and image count/size validation are server-side.
- OpenAI credentials are configured as a Functions secret rather than shipped in Flutter code.
- Usage increments and idempotency are implemented with a Firestore transaction.
- Scanner scoring and multiple shared validation/formatting rules have deterministic tests.
- The theme layer centralizes semantic colors and text roles; UI tests include semantics and reduced-motion cases.

Verification results are recorded in `TESTING_GAPS.md`. The source audit is risk-based, not a per-line certification.
