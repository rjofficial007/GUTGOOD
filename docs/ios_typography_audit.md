# GutGood Typography Audit

- **Date:** 16 October 2026
- **Status:** Shared typography system updated; static source review completed. Device rendering has not been checked.
- **Scope:** Flutter app and embedded `genz_insights` package.

> **Historical scope note (2026-11-02):** The embedded `packages/genz_insights` package referenced in this audit has since been removed from the repository. The package-specific paths and `GenzTypeScale` findings below describe the earlier audit scope; they are not current source paths. The app-wide typography observations remain historical and have not been revalidated on device in this follow-up.

## New system

Poppins is the single app typeface. The app registers its regular, medium, semibold, bold, and extra-bold faces, plus regular and semibold italics, in `pubspec.yaml`. `AppTextRole` defines semantic roles; `GenzTypeScale` aligns the Insights package with the same family and most of the same size steps. `AppTextStyles` keeps aliases that existing widgets still use.

| Role | Size | Weight / line height | Use |
|---|---:|---|---|
| Caption | 12 pt | Regular / 1.4 | Dense metadata |
| Footnote | 13 pt | Regular / 1.4 | Secondary information |
| Supporting | 14 pt | Regular / 1.5 | Compact descriptions |
| Body | 16 pt | Regular / 1.5–1.55 | Reading text and inputs |
| Small title | 18 pt | Semibold / 1.3 | Rows and subsections |
| Medium title | 22 pt | Semibold / 1.25 | Cards and sheets |
| Large title | 28 pt | Bold / 1.2 | Screen and section titles |
| Display | 34, 40, 48 pt | Bold / 1.1 | Hero copy and values |
| Metric | 24, 28, 32, 40, 48, 64, 80, 96 pt | Semibold–extra-bold / 1.1 | Scores and charts |

Letter spacing is based on the rendered size: titles at 24 pt and above use `-0.015em`; uppercase labels up to 14 pt use `0.05em`; body copy stays at zero. Text styles use unitless line height, and changing metric values use tabular figures. Flutter's ambient `TextScaler` remains enabled, and text inputs use 16 pt body text.

## Audit findings and changes

| Severity | Location | Before | After | Why |
|---|---|---|---|---|
| MEDIUM | `lib/core/theme/app_text_styles.dart`; `packages/genz_insights/lib/src/genz_theme.dart`; app text call sites | Many near-duplicate legacy role sizes across main and Insights code | The app now uses semantic `AppTextRole` values; Insights numeric styles use named `GenzTypeScale` steps | Reduces visual drift while preserving existing style accessors |
| MEDIUM | `pubspec.yaml`; `lib/app/theme/app_theme.dart`; `packages/genz_insights/lib/src/genz_theme.dart` | Main UI used platform aliases while Insights named a separate unbundled rounded font | Poppins registered once and used throughout the app | Keeps family and weight consistent across both experiences |
| MEDIUM | `lib/core/theme/app_text_styles.dart`; `packages/genz_insights/lib/src/genz_theme.dart`; Insights style call sites | Several display styles used very tight leading and weights above the available font faces | Display leading is at least 1.1; weights map to registered 400–800 faces | Avoids clipped display text and synthesized weights |
| MEDIUM | `lib/app/theme/app_theme.dart`; `lib/features/insights/presentation/widgets/bento/insight_bento_history.dart` | Insights history search inherited 14 pt text | Search fields now use the 16 pt body role | Avoids mobile browser zoom and keeps form text readable |

## Verification

- Source search confirms there are no remaining raw numeric `fontSize` declarations outside the central `AppTextStyles` and `GenzTypeScale` definitions; Insights values use named scale constants.
- Source search confirms no 100, 200, 300, or 900 weights remain in the app or Insights package.
- Source search confirms Poppins is the primary family; system fallback remains available, and monospace stays reserved for code content.
- App inputs inherit or specify the 16 pt body role.
- Dynamic text scaling remains enabled. One intentional `TextScaler.noScaling` use remains on decorative emoji artwork.
- Flutter formatting, analysis, tests, builds, and simulator/device layout checks were not run in this pass.

The maintained typography specification is in `docs/4_frontend_and_integration.md`, section **2. Typography Specification**.
