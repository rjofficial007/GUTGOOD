# AI Data Generation, Firestore Persistence, and Caching

**Source review date:** 2026-11-02  
**Status:** Describes the checked-in Flutter and Firebase implementation; it is not a guarantee that every AI result is durably saved.

## The short answer

GutGood does **not** have one global Firestore cache for every AI response. Each feature has its own save and reuse policy. Chat text, qualifying scan records, swap recommendations, and some on-demand explanations can be persisted. Some structured AI output is intentionally not copied wholesale into Firestore, and some valid generated content can still be shown when its optional cache write fails.

Firestore persistence and an in-process memory cache are different: a memory hit lasts only while that app process is alive. A Firestore cache hit can be reused after reopening the screen or app, provided the cached document still matches the current request context and prompt version.

## What is generated, saved, and reused

| Feature/data | When generation happens | Firestore location and saved form | Reuse / regeneration behavior |
|---|---|---|---|
| **Chat response** | For each new AI chat turn. | `user_profiles/{uid}/chat_history/{localId}` stores the assistant text and a deliberately slim message record, including IDs/previews and relevant tag data such as `symptomLogs` and `swapData`. New writes do **not** copy the full `analysisResult` object into the chat document. Qualifying scan, meal, and symptom records are saved separately to `scan_history` and/or `journal_logs` by the shared event persister. | Existing chat history is fetched to rehydrate prior turns; opening a saved conversation does not itself regenerate those turns. A new user request generates a new response. If saving a message fails, the current in-memory response may still be visible but may not be available after restart. Legacy full chat documents remain readable. |
| **AI scan analysis** | During an eligible photo/label/menu analysis; barcode product lookup may also use Open Food Facts and deterministic scoring. | Persisted scan information is stored under `user_profiles/{uid}/scan_history/{scanId}` when that scan flow saves it. A meal projection in `journal_logs` is separately gated by the scan/consumption flow. The scan record is the source for scan details; chat history keeps a compact preview and scan ID. | Barcode product-data caching and scan-history reuse are Scanner-owned. A new scan or new AI analysis can make a new request; viewing saved history can load the saved scan. The full model response is not duplicated into the new chat document. |
| **Core Insights and score** | Deterministically recomputed by the client when an Insights refresh is requested or scheduled. | `user_profiles/{uid}/insights/rule_based_latest` stores the latest rule-built snapshot; `pattern_data/latest` stores the latest patterns; `gut_scores/{id}` stores score records and aggregates. These are not AI-generated insight summaries. | The latest saved snapshot is shown while refresh runs and is replaced/updated by the rule-based path. Weekly recap data is part of the rule-based summary; it does not mean the ongoing score is an AI output. |
| **Optional cross-pattern AI explanation** | On the user's explicit request, when the saved rule-based findings meet the eligibility rule. | `aiInterpretation` is stored on the current `insights/rule_based_latest` document, with evidence, profile, and prompt-version fingerprints. | Reused only while its date, evidence, profile context, and prompt version match. Otherwise it is generated again. This copy cannot recalculate the score or change detected findings. |
| **Pattern detail AI copy** (`whyItMatters`, tips, foods to try) | When a user opens a pattern detail with enough evidence and no valid matching detail cache exists. | `patternDetailExplanations` is stored as a map on `insights/rule_based_latest`, keyed to the pattern and containing evidence/profile fingerprints and prompt version. | A valid matching entry is shown without another AI call. **Current reliability note:** the generated detail is returned to the UI before its Firestore save finishes; a rejected or interrupted write can cause generation again on a later open. |
| **Better food swaps** | When the Insights flow has eligible negative food evidence and needs alternatives for the selected logged foods. The request includes available food evidence and relevant goals, sensitivities, lifestyle, and enabled cycle phase. | `user_profiles/{uid}/swap_recommendations/{sourceHash}` stores the source food, alternatives, a context hash, prompt version, and update time. The document is keyed by normalized source food. | The use case checks a process memory cache, an eligible recommendation already in the Insight, then the Firestore cache before asking AI. Firestore cache matching depends on request context and prompt version. Memory cache is process-only (five-minute TTL). A save failure is logged and does not discard usable alternatives, so the next load can generate again. |
| **Swap detail enrichment** (benefits, ingredients, nutrition, GutGood tip) | On first opening a swap detail when no complete matching detail entry is cached. It is on-demand; the list/card recommendation response does not need to carry this full detail payload. | Stored in the `detailEnrichments` map on the same `swap_recommendations/{sourceHash}` document. Each entry is keyed by source, alternative, context hash, and prompt version. The service retains at most 20 detail entries per source document. | The screen checks in-flight/process memory and Firestore before requesting AI. A valid cache hit avoids generation. After generating a valid response, the use case waits for up to two Firestore save attempts (250 ms between attempts); it still displays valid details if both writes fail, so a later visit may generate them again. Profile context participates in cache identity. Nutrition values in this detail response are typical-serving AI estimates, not verified laboratory or product-label values. |
| **Cycle Sync screen guidance** | It is selected from local curated phase guidance when the user opens the screen; the screen does not call AI for its phase cards and food lists. | The user's cycle setting is profile data. The curated phase guidance and food-card content are maintained in `lib/features/profile/presentation/data/cycle_sync_data.dart`, not generated and cached per user in Firestore. | Changing the selected phase changes which curated local guidance is shown. AI cycle insight text included in a scan/chat analysis follows the persistence rules for that scan/chat record. |

## Cache identity and refresh rules

AI-derived caches are scoped to the authenticated user's Firestore path. Swap cache identity also includes normalized food names, relevant request context, and a prompt version. Pattern explanations include the detected evidence and relevant profile context. These checks prevent stale copy from silently being reused after a meaningful input or prompt change.

The raw prompt and full profile are not written into the swap cache document; the cache stores a context hash and the generated result. Chat history stores the assistant's response text and selected compact structured data, not a universal archive of the raw model envelope. Firestore also contains other source records and model-specific data; there is no single collection where every AI response is duplicated.

## Persistence and product behavior

- Treat a cache write as a separate reliability boundary from successful AI generation. A write failure should not discard a valid response already generated for the current screen, but the app must not imply that the response was saved for next time.
- When no valid cache exists, generation can happen again. This is expected for on-demand details unless the prior cache write succeeded.
- The current swap-detail use case waits for and retries the cache write. Pattern-detail explanations currently use a fire-and-forget save, so their durability is weaker.
- Continue using feature-owned validation and persistence gates. Do not save unvalidated or incomplete AI payloads merely to make a cache hit appear complete.
- Do not describe an AI estimate or typical ingredient list as a verified label/recipe. Firestore storage preserves the result; it does not independently verify its claims.
- Firestore rules enforce per-user ownership and document-size limits. They do not make user-owned food or health records factually verified.

## Code references

- Chat message serialization and Firestore read/write: `lib/core/models/chat/chat_message.dart`, `lib/infrastructure/firebase/firestore/chat_firestore_service.dart`, `lib/features/chat/presentation/providers/chat_composer_stream.dart`.
- Structured chat/scan/log persistence: `lib/features/chat/application/usecases/persist_ai_response_usecase.dart`, `lib/features/logs/data/services/domain_event_persister.dart`.
- Rule-based Insight and score generation: `lib/features/insights/application/usecases/generate_insight_usecase.dart`, `lib/infrastructure/firebase/firestore/insight_firestore_service.dart`, `lib/infrastructure/firebase/firestore/gut_score_firestore_service.dart`.
- AI pattern explanations: `lib/features/insights/application/usecases/generate_insight_ai_interpretation_usecase.dart`.
- Better food swaps and details: `lib/features/insights/application/usecases/get_better_food_swaps_usecase.dart`, `lib/features/insights/application/usecases/generate_swap_detail_usecase.dart`, `lib/infrastructure/firebase/firestore/swap_recommendation_firestore_service.dart`.
- Cycle phase source data: `lib/features/profile/presentation/data/cycle_sync_data.dart`.
- User-scoped rules: `firestore.rules`.

