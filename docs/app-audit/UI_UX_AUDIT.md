# UI/UX Audit

## Scope

This is a source and design-system review, not a visual sign-off. I inspected the Flutter design tokens, representative screens/widgets, accessibility tests, and the written frontend specification. I did not run the app on a simulator or device, and the HTML screen gallery was not rendered in a browser. Therefore claims about layout clipping, contrast in actual pixels, and real-device behavior remain unverified.

## Strengths found

- `AppPalette`, `AppColorScheme`, `AppTextStyles`, `AppVisualStyle`, and theme extensions centralize shared visual choices.
- App-wide light/dark themes are registered through the app composition. Profile exposes theme selection.
- Shared UI uses `SafeArea`, `LayoutBuilder`, and responsive helpers in relevant screens; chat and scanner account for keyboard/safe-area behavior.
- Semantic names/actions, reduced-motion helpers, and accessibility tests are present across shared buttons, sheets, chat, scanner, Insights, and profile.
- The written design rule sets a 44×44 pt/dp minimum touch target on both platforms (`docs/4_frontend_and_integration.md:163-164`).

## Verified usability issue

| ID | Module / location | Category / severity | Current behavior and evidence | Root cause | Impact | Recommendation | Complexity / dependencies | Verification |
|---|---|---|---|---|---|---|---|---|
| UI-01 | Insights Bento history search/sort and `BentoSegmentedTabs`; `insight_bento_history.dart:240-251,610-624`, `bento_segmented_tabs.dart:95-109` | UI accessibility / Medium | Cupertino branch adds a 44×44 bound; Material branch puts compact icon/text visuals inside `GestureDetector`. Search icon is 16 logical pixels with right padding only; sort and segmented controls have no minimum hit bound. | Minimum touch sizing is applied in the Cupertino branch but omitted from Material controls. | Android users can miss small controls; this also conflicts with the shared 44×44 dp rule in `docs/4_frontend_and_integration.md:163-164`. | Keep compact visuals while giving the full Android hit area at least 44×44 dp and preserving semantic button labels/actions. | Low; no dependency. | Add widget tests for actual hit bounds and semantics on both platforms at narrow width and larger text scale; inspect the innermost actionable render object rather than an arbitrary ancestor. |

## Screen-level review

| Area | Source behavior observed | Review / follow-up |
|---|---|---|
| Welcome, login, onboarding | Dedicated screens and form widgets; onboarding includes profile and optional cycle information. | Run first-use flow on small phones with large text and keyboard open; confirm errors and back navigation preserve entered values. No runtime observation was possible. |
| Chat | Streaming, attachments, empty suggestions, offline indicator, jump-to-latest, and message semantics are represented in source. | Verify long responses, keyboard resizing, retry/offline queue feedback, and screen-reader announcement of streaming completion on both platforms. |
| Scanner | Permission overlay, camera preview, shutter, scanning animation, and gallery fallback exist. | Verify camera permission denial/recovery and focus/contrast on real hardware; animation timing and camera startup depend on native plugin lifecycle. |
| Insights | Bento feed, loading/empty/error state widgets, history/details, patterns, charts, and theme extensions exist. | Confirm visual hierarchy, chart labels, dynamic type, and long localized/user-generated content on device. No redesign is recommended from source alone. |
| History | Separate product, label, menu, meal, and symptom paths are combined in the UI. | Distinguish empty results from data-load failures; see CQ-01. Test mixed histories and pagination; see PERF-01. |
| Profile/paywall | Reusable sections, theme controls, paywall components, semantic footer actions, and purchase state exist. Premium debug switch is intentional for development subscription-free checks. | Verify purchase cancellation/restore and error copy in sandbox. Before release, confirm the debug switch is absent from release UI and do not treat client premium state as a production access boundary. |

## Accessibility and responsive checks

- Shared target sizing is inconsistent with its cross-platform spec in the three Android Insights history controls above.
- No color-contrast failure was confirmed from source; palette pairs were not exhaustively measured or rendered.
- Several UI tests explicitly exercise semantics, reduced motion, platform-specific targets, and responsive width. The current full suite contains failures; see `TESTING_GAPS.md` before relying on those checks.
- Actual dynamic type, keyboard, camera inset, and dark-mode appearance require iOS/Android simulator or device verification.

## No redesign requested

The existing product identity and token system should be preserved. Address the hit-area defect and state/error clarity first; treat other visual choices as preferences until a screenshot or product decision identifies a concrete usability problem.
