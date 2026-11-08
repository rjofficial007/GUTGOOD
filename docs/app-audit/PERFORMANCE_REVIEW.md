# Performance Review

## Assessment and limits

The app already uses bounded image inputs, barcode caching, a chat outbox, scan pagination, server-side counters, and lazy Flutter lists/widgets in several surfaces. No device profiling, Firebase usage export, OpenAI cost report, or production latency data was available. Findings below are code-path risks, not measured bottlenecks.

## Findings and measurement candidates

| ID | Module / location | Category / severity | Evidence | Root cause | Impact | Recommendation | Complexity / dependencies | Verification |
|---|---|---|---|---|---|---|---|---|
| PERF-01 | History; `history_firestore_impl.dart:231-269`, `history_notifier.dart:182-198,241-247` | Correctness / Medium | Main history query limits to `limit * 2`, then filters `isLoggableProduct`; notifier page size is 20. | Filtering occurs after a bounded query, and short pages are treated as end-of-data. | If >50% of first 40 docs are excluded labels/menu/non-product records, later products are hidden and discarded docs still incur reads. | Normalize product-history query criteria with legacy compatibility, or iterate pages until requested product count is filled. Preserve ordering and legacy records. | Medium; consider migration/backfill only after legacy behavior is specified. | Seed mixed-history fixtures at different ratios; verify page size, ordering, no duplicates/skips; measure read counts before any migration. |
| PERF-02 | History scan save and score refresh; `history_firestore_impl.dart:59-65,74-118` | Performance / Medium (unmeasured) | Each saved scan awaits refresh, which reads current-week scans and journal entries, may fetch linked scans individually, calculates, and writes. | Refresh calls are serialized but queued calls are not coalesced. | Scan-save latency and reads can grow with active-week data; no production measurement confirms user impact. | Measure first. If material, coalesce pending refreshes per UID while preserving score formula, write ordering, and failure behavior. | Medium; no dependency if only instrumenting. | Record p50/p95 save/refresh duration and Firestore reads; add concurrent-save and failure-recovery coverage before scheduling changes. |
| PERF-03 | Startup; `app/bootstrap.dart:57-62` | Performance / Low (unmeasured) | Bootstrap waits for app/device metadata before `runApp`. | Plugin latency is on the startup path; observed latency is unavailable. | Could delay first frame on slower devices, but no delay has been measured. | Record cold-start time to first frame on low-end supported iOS/Android hardware; defer work only if it misses an agreed target. | Low to measure; code change only if profiling confirms impact. | Profile release builds on representative low-end devices. |
| PERF-04 | History/Insights/Scanner coordinators; e.g. `HistoryFirestoreServiceImpl` is 793 lines | Maintainability / Low | Large services/coordinators own several workflows. | Multiple responsibilities share large files; this is a reviewability concern, not evidence of a runtime bottleneck. | Makes read amplification and lifecycle work harder to review. | Instrument/profile first; split only when measurements and tests identify a concrete boundary. | Medium; no package change. | Track read/latency metrics and verify extracted workflows against existing tests if later changed. |

## Existing cost/performance controls

Swap details use an on-demand Firestore cache and a bounded in-process cache, avoiding repeated AI requests when the context/prompt key still matches. Pattern-detail generation currently starts its Firestore write asynchronously; a failed or interrupted write can cause a repeated request later. This is a durability issue, not a measured latency bottleneck. See `docs/AI_DATA_PERSISTENCE.md`.

- The proxy allowlists `gpt-4o-mini` and `gpt-4o`, and caps images at 4 per request and 1.6 million base64 characters each (`functions/src/config.ts`).
- Usage requests are transactionally counted with bounded idempotency keys and upstream-failure refunds.
- Open Food Facts responses have a local cache; chat images are compressed and pending uploads use a file-backed outbox.
- History has cursor/limit support; Firestore counter documents avoid some repeated full counts.
- Those controls do not establish a per-user token ceiling today: token counts are recorded for visibility, but not used to reject requests. Quota trust issues are covered under SEC-01/02; the premium override is intentional during development and is a production release gate.

## Profiling plan

1. Capture cold start to first frame on representative low/mid-tier iOS and Android devices.
2. Measure scan save p50/p95, read/write counts, and queue behavior with empty, normal, and dense weekly journals.
3. Measure history page read amplification at realistic label/menu/product mixes.
4. Track AI request count, tokens per user/type/day, proxy latency to first byte/token, upstream errors, and refunds. Use redacted identifiers and avoid prompt/health text in logs.
5. Establish acceptance targets with product/operations before optimizing; do not optimize from guessed scale.
