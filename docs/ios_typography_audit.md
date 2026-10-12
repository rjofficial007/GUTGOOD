# iPhone Typography Audit & Validation

- **Date:** 12 October 2026
- **Status:** Source implementation and static review complete; simulator/device visual validation is still pending.
- **Target:** Existing Flutter iPhone application. This is not an Android, tablet, or desktop typography optimization pass.

## Executive summary

The main app now has a centralized iOS-oriented semantic type scale, uses Flutter's supported Cupertino system-font aliases for SF system text/display on Apple platforms, and leaves normal Flutter text scaling enabled. App and main Insights/Bento styles were updated alongside the global theme. GenZ Insights is intentionally excluded at the user's direction and retains its pre-existing typography unchanged.

The typography changes preserve the established wording and feature actions; selected all-caps presentation labels were changed to natural case. Existing brand colors and navigation behavior were not intentionally changed by this typography pass. No SF font assets or external runtime dependencies were added. All main-app typography roles and style variants are defined in `lib/core/theme/app_text_styles.dart`; GenZ Insights keeps its existing independent typography and remains untouched.

## Audit findings and decisions

### Font families

- Standard UI and reading styles use `CupertinoSystemText`; titles and large numerals use `CupertinoSystemDisplay` where appropriate.
- Flutter documents these aliases as the system text/display families on Apple platforms, with platform fallback elsewhere. The app does not bundle SF font files. See [Flutter `TextStyle.fontFamily`](https://api.flutter.dev/flutter/painting/TextStyle/fontFamily.html).
- `InsightTheme` and `InsightBentoTheme` retain compatibility aliases that point to the shared system families; Bento metrics are layout-only.
- GenZ Insights is excluded from this pass and retains its existing `GenzFonts`, `GenzStyles`, `SF Pro Rounded` name, and CSS-family fallback list unchanged.
- The old InterTight registration was removed from the main app.

### Semantic scale

Sizes below are logical points before Flutter applies the ambient text scaler. Compatibility aliases remain for existing call sites.

| Semantic role | App token(s) | Base size | Weight / line-height guidance | Intended use |
|---|---|---:|---|---|
| Large title | `largeTitle`, `displaySm` | 34 pt | Regular; 1.18 | Screen-level title |
| Title 1 | `title1`, `headingLg` | 28 pt | Regular / semibold; 1.22 | Main section title |
| Title 2 | `title2`, `headingMd` | 22 pt | Regular / semibold; 1.25 | Card or sheet heading |
| Title 3 | `title3`, `headingSm` | 20 pt | Regular / semibold; 1.30 | Subsection heading |
| Headline | `headline`, `title` | 17 pt | Semibold; 1.30 | Row title and control label |
| Body | `bodyText`, `bodyLg` | 17 pt | Regular; 1.45 | Primary reading text |
| Callout | `callout`, `body` | 16 pt | Regular; 1.40 | Compact body and input text |
| Subheadline | `subheadline`, `bodySm` | 15 pt | Regular; 1.40 | Supporting copy |
| Footnote | `footnote`, `label` | 13 pt | Regular; 1.35 | Secondary information |
| Caption 1 | `caption1`, `caption` | 12 pt | Regular; 1.30 | Metadata and tab labels |
| Comfortable caption | `captionComfortable` | 12 pt | Regular; 1.35 | Insight labels needing slightly more leading |
| Caption 2 | `caption2`, `captionTiny` | 11 pt | Regular; 1.25 | Dense secondary metadata only |
| Buttons | `button`, `buttonSmall` | 17 / 15 pt | Semibold; 1.25 / 1.30 | Primary / compact actions |
| Display art | `displayHero`, `displayLg`, `displayMd` | 72 / 56 / 44 pt | Semibold/bold; 1.05–1.12 | Score art and prominent numerals |

`Responsive.readableSp` keeps sizes in logical points instead of scaling them down with viewport width/height, and applies a 12 pt floor to legacy ad-hoc compact sizes. The explicit 11 pt semantic `caption2` role is retained for sparse metadata. Larger styles use the display alias; body, controls, and metadata use the text alias. Weights and tracking were also simplified in the reviewed presentation areas to avoid unnecessary extra-bold text and negative letter spacing.

### Central role registry and migration

- The single main-app role/weight/line-height registry lives in `lib/core/theme/app_text_styles.dart` (`AppTextRole`, `AppTextWeight`, and `AppTextStyles.resolve`). It also maps semantic roles into `TextTheme` and retains the app's color-aware `BuildContext` accessors. Content- or chart-driven sizes use `AppTextStyles.fromSize` only when a fixed role would not describe the value.
- Main app screen and widget styles use those semantic roles or system-family tokens; local state/brand colors remain `copyWith` overrides. `BentoMetrics` contains layout geometry only; score/chart numerals retain distinct metric roles.
- GenZ Insights is intentionally not migrated: it retains its existing local `GenzFonts`/`GenzStyles` and does not import or depend on the app typography file.
- Main app text sizes previously set by raw `fontSize` overrides now reference central role sizes, and explicit weights use `AppTextWeight`. Dynamic TextScaler behavior remains with Flutter's ambient `MediaQuery`.

### Dynamic Type and layout

- Main app `Text`, Material controls, and Cupertino controls retain Flutter's ambient `MediaQuery.textScaler`. No maximum text scale or shrink-to-fit policy is introduced in the app.
- The sole intentional `TextScaler.noScaling` use found in main app source is a decorative emoji in `bento_food_tiles.dart`; it is artwork, not informational text. Its size is intentionally tile-relative.
- Main app text sizing formerly tied to viewport `.sp` was migrated to `readableSp`; `.sp`, `.w`, and `.h` remain for proportional icons, artwork, and non-text geometry.
- Chat action cards, scanner serving labels, journal metadata, and main-app Insights/Bento cards, titles, and supporting copy now wrap or expand in the reviewed paths. Arc/learning card height responds to text scaling instead of relying on a fixed text-height assumption.
- Main app light and dark theme text styles use the shared scale and preserve the existing palette; GenZ typography remains unchanged.

### Intentional compact patterns retained

- Navigation-bar titles remain single-line/ellipsized, consistent with the constrained native navigation-bar pattern; leading-title defaults and pre-existing explicit centered-title overrides are unchanged.
- Chart-axis day initials remain one character. Compact sort/filter chips live in horizontal scrolling controls.
- The chat composer remains a multi-line input with a five-line visual maximum; the input can scroll after reaching that height and no text scaler is disabled.
- Better-swap cards retain a four-line reason *preview*; the card action opens the full swap detail. This is the only reviewed multi-line preview cap retained in ordinary feature text.

## Preserved behavior and scope

- The main shell keeps its existing row-style bottom bar and tab routing. Its active label remains the existing theme-primary color, not the green success color.
- The Chat Premium CTA keeps its existing app-bar placement and tap action.
- No business, integration, or data-model API changes were introduced by the typography edits; existing widget constructor compatibility, feature callbacks, routes, and back behavior are retained. Existing light/dark brand colors are retained.
- The audit targets iPhone/iOS conventions. Other platforms receive Flutter's normal system-font fallback; no platform-specific Android/tablet/desktop typography tuning was added.

## Validation report

### Static checks performed

| Check | Result |
|---|---|
| `git diff --check` | **Passed** after the central typography migration. |
| Dart lexical/delimiter comparison | **Passed as a source-level check:** 220 changed/new non-GenZ Dart files were compared with `HEAD` or checked for balanced delimiters using Pygments; zero delimiter mismatches were found. GenZ files are unchanged and excluded. This is not a Dart parser or analyzer. |
| Typography source audit | **Passed for the main app:** zero inline `TextStyle(...)` constructors remain outside `lib/core/theme/app_text_styles.dart`. Explicit app font-size overrides use `AppTextRole`; `fromSize` remains for dynamic/content- or geometry-driven cases. No raw `FontWeight` constants, nonzero numeric tracking overrides, or hard-coded non-monospace font-family strings remain in main app source. GenZ is excluded and retains its pre-existing style definitions. |
| Centralization guard | Added a test that scans main-app `lib/` sources and fails if `TextStyle(...)` or `TextTheme(...)` is constructed outside `lib/core/theme/app_text_styles.dart`. The equivalent source scan passes; the Flutter test itself was not run because Flutter is unavailable. |
| Theme/import checks | **Passed:** the main app's styles and Material `TextTheme` mapping are centralized in `lib/core/theme/app_text_styles.dart`; import-order scan found no out-of-order directives. Root, GenZ package, and lock YAML parsed successfully. GenZ remains independent and unchanged. |
| Font/scaling searches | The main app no longer registers InterTight or hard-codes SF family names. GenZ intentionally retains its pre-existing `SF Pro Rounded`/CSS fallback references. No app text-scale cap or forced small-text scaler remains; the decorative app emoji is the only `TextScaler.noScaling` use found. |
| Direct `.sp` text-size search | In the main app, the only `.sp`-sized text-art case is the decorative emoji; remaining `.sp` uses are proportional icon/geometry sizing. GenZ is left unchanged. |
| Legacy uppercase-label call sites | No current product-detail tag call site requests uppercasing; the optional constructor argument remains for source compatibility. |
| Untracked whitespace check | No trailing whitespace found in the new app typography test and audit files. |

### Analyzer follow-up

A later analyzer output supplied by the user identified missing `.w`/`.h` extensions in `scan_result_inline_card.dart` and an unused `app_sizes.dart` import in `product_detail_header_tag.dart`; the missing `responsive.dart` import and unused import have been corrected. A subsequent test-analyzer report exposed Flutter API mismatches in the accessibility/theme tests; those tests now inspect `ThemeData.textTheme`, `SemanticsNode.flagsCollection`/`getSemanticsData()`, and `Semantics.properties`, and use the current icon and constructor APIs. The listed const, cascade, expression-body, import-order, collection-element, and const-literal lints have also been addressed in the current source. The Firestore mock test in this checkout already has a file-level `subtype_of_sealed_class` ignore for mocktail doubles of Firestore's sealed SDK types; a fresh analyzer/test run is still needed to confirm the fixes.

### Not run / not verified

Flutter and Dart executables are unavailable in this workspace. Therefore `dart format`, `flutter pub get`, `flutter analyze`, `flutter test`, an iOS build, and simulator/device execution were **not run**. Pub resolution after the typography-file consolidation remains unverified; the root `pubspec.yaml` and `pubspec.lock` contain no local typography-package dependency. No claim of iPhone runtime testing is made. Lexical checks cannot confirm Flutter types, imports, rendering, overflow behavior, or accessibility semantics at runtime.

### Required device/simulator follow-up

| Scenario | Status |
|---|---|
| Compact iPhone and large iPhone; portrait layout | Pending |
| Default text size and the largest iOS accessibility text sizes | Pending |
| Long product names, journal descriptions, chat messages, and translated/long labels | Pending |
| Dense Insights/Bento cards, charts, and history rows | Pending |
| Chat composer, action cards, premium CTA, retry/copy/image-preview controls | Pending |
| Scanner result sheet, serving toggle, swap preview/detail, empty/loading/error states | Pending |
| Buttons, fields, chips, app bars, bottom bar, and modal sheets | Pending |
| Light and dark appearance | Pending |
| Keyboard open/closed and system safe-area behavior | Pending |

## Source of truth

The maintained token and component specification is `docs/4_frontend_and_integration.md`, section **2. Typography Specification**. This audit records the implementation decisions and the limits of validation for this pass.
