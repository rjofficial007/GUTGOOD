# 4. Frontend & Integration Specification

> **Design System Basis:** Apple Human Interface Guidelines (HIG), iPhone-first
> **Theme Engine:** `AppPalette` + `AppColorScheme` (`ThemeExtension`)
> **Typography:** Native iOS system text/display aliases; no custom UI font is registered
> **Current source alignment:** 2026-10-11
> **Document Purpose:** Complete frontend design tokens, component ownership, layout specifications, and external integration contracts.

---

## 1. Color Palette & Adaptive Semantic Tokens

GutGood uses a centralized atomic color palette (`AppPalette`) mapped to a reactive `AppColorScheme` `ThemeExtension` accessible via `context.appColorScheme`. It automatically adapts across Light and Dark theme modes.

### 1.1 Atomic Palette (`AppPalette`)

| Token Name | Hex Value | Usage Context |
|---|---|---|
| `white` | `#FFFFFF` | Light cards, primary background, dark text |
| `black` | `#0A0A0A` | Light text primary, dark primary surface |
| `gray25` / `gray50` | `#FCFCFD` / `#F7F7F8` | Light secondary background, input fills |
| `gray100` / `gray200` | `#F0F0F2` / `#E4E4E8` | Light list dividers, borders, shimmer base |
| `gray400` / `gray500` | `#9CA0AB` / `#6E7280` | Muted text, disabled icons |
| `gray600` / `gray700` | `#4A4E5A` / `#2D3039` | Subtitles, dark borders |
| `gray800` | `#1A1C22` | Dark shimmer base, elevated dark fills |
| `darkPrimary` | `#000000` | Dark theme main background |
| `darkCard` | `#0D0D0D` | Dark card fill |
| `darkElevated` | `#1A1A1A` | Dark AI response bubble & floating container |
| `darkBorder` | `#1F1F1F` | Dark theme subtle hairline borders |

---

### 1.2 Reactive Theme Scheme (`AppColorScheme`)

Accessible via `context.appColorScheme`:

| Semantic Token | Light Mode Value | Dark Mode Value | Application |
|---|---|---|---|
| **`screenBackground`** | `#F4F5F7` | `#000000` | Full-screen canvas background |
| **`cardBackground`** | `#FFFFFF` | `#000000` | Primary list cards & grouped containers |
| **`elevatedSurface`** | `#FFFFFF` | `#0D0D0D` | Floating sheets, modals, hero cards |
| **`aiResponseBackground`** | `#F7F7F7` | `#1A1A1A` | AI Chat response bubble background |
| **`textPrimary`** | `#0A0A0A` | `#F5F7FA` | Primary headings, body copy |
| **`textSecondary`** | `#4A4E5A` | `#B8C0CC` | Subtitles, section headers, timestamps |
| **`textMuted`** | `#6E7280` | `#8D96A5` | Placeholder text, secondary details |
| **`border`** | `#E4E4E8` | `#1F1F1F` | 0.5pt hairline dividers and card borders |
| **`borderSubtle`** | `rgba(228,228,232, 0.50)` | `rgba(31,31,31, 0.50)` | Subtle inner card dividers |
| **`success`** | `#1F7A3D` | `#22C55E` | Positive status, excellent score band, primary CTA |
| **`softSuccess`** | `#E7F6E7` | `#1E3A1E` | Light green badge fill |
| **`error`** | `#C4302B` | `#C4302B` | Poor health band, high risk additives, delete actions |
| **`softError`** | `#FFF1F0` | `#3A1E1E` | Light red badge fill |
| **`warning`** | `#FFAB40` | `#FFAB40` | Fair health band, moderate risk additives |
| **`softWarning`** | `#FFF4E5` | `#3A2A1E` | Light orange badge fill |
| **`info`** | `#1D4ED8` | `#1D4ED8` | Educational links, informational badges |
| **`lavender`** | `#F1F0FF` | `#2A2E3A` | AI highlight cards, feature callouts |

---

## 2. Typography Specification

### 2.1 Standard UI Typography (`AppTextStyles`)
The scale follows iOS system text styles and uses logical points. Reading text is 17pt; headings use restrained semibold weights, and secondary information uses 13pt/12pt roles. All standard roles inherit Flutter's ambient text scaler.

| iOS role / app alias | Size (pt) | Weight | Line height | Typical use |
|---|---:|---|---:|---|
| Large Title / `largeTitle`, `displaySm` | 34 | Regular (w400) | 1.18 | Screen-level titles |
| Title 1 / `title1`, `headingLg` | 28 | Regular / Semibold | 1.22 | Large section titles |
| Title 2 / `title2`, `headingMd` | 22 | Regular / Semibold | 1.25 | Card or sheet headings |
| Title 3 / `title3`, `headingSm` | 20 | Regular / Semibold | 1.30 | Subsection headings |
| Headline / `headline`, `title` | 17 | Semibold (w600) | 1.30 | Navigation, controls, row titles |
| Body / `bodyText`, `bodyLg` | 17 | Regular (w400) | 1.45 | **Primary reading style** |
| Callout / `callout`, `body` | 16 | Regular (w400) | 1.40 | Compact body copy, inputs |
| Subheadline / `subheadline`, `bodySm` | 15 | Regular (w400) | 1.40 | Supporting copy |
| Footnote / `footnote`, `label` | 13 | Regular (w400) | 1.35 | Form help and secondary information |
| Caption 1 / `caption1`, `caption` | 12 | Regular (w400) | 1.30 | Tab labels, metadata |
| Caption 2 / `caption2`, `captionTiny` | 11 | Regular (w400) | 1.25 | Dense, secondary metadata only |
| Buttons / `button`, `buttonSmall` | 17 / 15 | Semibold (w600) | 1.25 / 1.30 | Primary and compact actions |

Legacy names (`heading*`, `body*`, `label*`, `caption*`) remain as aliases so existing screens use the shared scale while they are migrated. Large illustrative numerals/display styles remain distinct from the semantic heading scale. The light and dark `ThemeData.textTheme`, Material controls, Cupertino text theme, app bars, inputs, and button styles are wired to these tokens.

Standard app styles use Flutter's `CupertinoSystemText` / `CupertinoSystemDisplay` aliases. Reading, control, and metadata roles use the text alias; 20pt-and-up title/display roles and prominent numerals use the display alias. On iOS these resolve to Apple's system SF faces without bundling or registering SF assets. The main app's Insights and Bento themes reference the same aliases; the former InterTight custom font registration has been removed. GenZ Insights is intentionally excluded from this typography extraction and retains its existing `SF Pro Rounded` family name and CSS fallback list. See [Flutter's `TextStyle.fontFamily` API](https://api.flutter.dev/flutter/painting/TextStyle/fontFamily.html) for the supported system-family alias behavior and non-Apple fallback.

### 2.2 Dynamic Type and wrapping
`Text` and standard Material/Cupertino controls retain Flutter's ambient `MediaQuery.textScaler`; the app does not cap accessibility sizes or force text to shrink. `Responsive.readableSp` now returns point sizes without viewport-width/height scaling, with a 12pt floor for legacy ad-hoc compact sizes. The explicit iOS `caption2` semantic role remains 11pt. The legacy `.sp` extension remains for proportional icon/geometry sizes and decorative emoji artwork; emoji is the sole intentional `TextScaler.noScaling` use identified in the audit. Welcome content, chat action cards, scanner mode labels, journal metadata, Insights cards, and buttons now wrap/expand rather than relying on aggressive fit-to-width or fixed one-line clipping.

Compact and accessibility text sizes, long strings, dense cards, chat, controls, sheets and dark mode still require on-device visual verification. `AccessibilityMotion` continues to suppress app-owned motion when Reduce Motion or Flutter's `disableAnimations` flag is active; route transitions otherwise delegate to the platform's normal builder.

---

## 3. Core Component Architecture

### 3.0 Shared visual system and platform-native behavior

- Existing `AppVisualStyle`, Material/Cupertino widget selection, GoRouter route stacks, platform transition builders, and system-back behavior are preserved. This typography pass targets iPhone/iOS conventions; it adds no Android-, tablet-, or desktop-specific type sizing or layout optimization. Shared semantic theme roles remain available to existing Material controls.
- The main shell retains the pre-existing custom row-style bottom bar and `StatefulNavigationShell.goBranch`; only its label typography uses the shared 12pt tab-label tokens. The selected state remains the existing non-green theme primary, and the safe-area inset and route ownership remain unchanged.
- Insights, History, and Profile use collapsible `CupertinoSliverNavigationBar` large titles on both platforms. Secondary All Scans, Saved Foods, Insight History, and Notifications archive screens follow the same visual pattern. History refresh controls use the shared iOS-style sliver indicator while retaining the same refresh callbacks. Insights and journal filters use grouped segmented-control styling with 44pt minimum targets on both platforms.
- Shared app bars retain the established leading-title defaults and any existing explicit centered-title overrides. `GutSliverAppBar` keeps Flutter's `SliverAppBar` and forwards `floating`, `pinned`, `snap`, and `forceElevated`, preserving scroll interaction; typography changes do not alter title alignment or back/navigation behavior.
- `GutTextField` and Bento Insights search keep their existing native input widgets and keyboard behavior. This typography pass targets iPhone/iOS conventions; it does not add Android-, tablet-, or desktop-specific text sizing. Reusable controls and feature screens use the shared system-font aliases and remain subject to ambient Dynamic Type.
- The shared modal-sheet helper preserves Android's Material bottom-sheet route and iOS's Cupertino modal route. Sheet content follows the common appearance. Journal date/time pickers and the optional meal selector retain native platform selection behavior; the Android confirmation sheet keeps Material modal routing. Informational alerts share Cupertino-styled alert content while retaining the Android Material dialog route.
- Chat keeps Android's Material text input and keyboard behavior, while iOS uses its Cupertino field. Suggestion chips share 44pt targets. The shared tab bar includes the real platform's bottom system inset; the chat composer does not add a second bottom gap, and Scaffold still handles keyboard resizing.
- Transient feedback uses the shared restrained floating snackbar style on both platforms. Icons continue to come from the cross-platform Lucide icon package; the app does not bundle Apple-only SF Symbols or fonts.

```
                                    [GutGood UI System]
                                             │
      ┌────────────────────┬─────────────────┼─────────────────┬───────────────────┐
      ▼                    ▼                 ▼                 ▼                   ▼
 [GutAppBar]         [GutTextField]   [GutSectionCard]   [InsightsFeed]     [OfflineBanner]
 • Frosted Glass     • Focus Border   • 12pt Radius       • Modular Grid    • Non-blocking
 • Dynamic Title     • Clear Button   • Hairline Stroke   • SF System Type • Connection Alert
```

### 3.1 `GutAppBar`
* **Style:** Preserves the established leading-title defaults and existing explicit centered-title overrides, with semantic surface colors, zero-elevation app-bar treatment, and a subtle hairline on sliver bars.
* **Behavior:** `GutSliverAppBar` remains a Flutter `SliverAppBar` and forwards its floating, pinned, snap, and force-elevation settings. Primary large-title screens use `CupertinoSliverNavigationBar` directly on both platforms.

### 3.2 `GutTextField` & `GutSearchField`
* **Style:** Cupertino and Material input implementations share the same semantic fill, border, hint, prefix-icon, and cursor colors; Android keeps the Material input widget and its keyboard/selection behavior.
* **Affordances:** Optional prefix icon and content padding; non-obscured `GutTextField` controls and Bento history search share a trailing clear action on both platforms while populated. Password fields and the chat composer omit it.

### 3.3 `GutSection` & `GutSectionCard`
* **Card Radius:** Standardized `12pt` continuous rounded border (`BorderRadius.circular(12)`).
* **Border Stroke:** 0.5pt hairline border (`borderSubtle`).
* **Padding:** 16pt horizontal, 12pt vertical inner padding.

### 3.4 `InsightsFeed`, Bento cards, and semantic feed widgets
* **Feed shell:** `lib/features/insights/presentation/widgets/insight_feed/insights_feed.dart` and `insights_feed_shell.dart` own the current semantic Insights feed.
* **Deterministic view models:** `InsightFeedDerivations` builds improving/watch data and applies deterministic fallbacks before widgets render.
* **Bento surfaces:** `lib/features/insights/presentation/widgets/bento/` owns the separate Bento cards, charts, recap, history, and pattern screens.
* **Grid spans:** Supports compact metrics, horizontal patterns, and hero Gut Score/experiment blocks.
* **Theme styling:** Uses the shared native system typography aliases through `InsightTheme` / `InsightBentoTheme`, with semantic point sizes and ambient text scaling. No standalone legacy-version widget path is retained.

### 3.5 `ScannerOverlay`
* **Visuals:** Camera viewfinder with rounded corner target guides, active scanning laser line animation, and flash toggle button.

### 3.6 `OfflineBanner` & `VerificationOverlay`
* **OfflineBanner:** Top floating banner indicating lost internet connectivity without obstructing app usage.
* **VerificationOverlay:** Full-screen translucent blur modal indicating guest account migration or secure operation processing.

### 3.7 Ownership and import rules

- App-wide tokens and reusable core widgets live under `lib/core/`.
- Insights-only cards, feed derivations, pages, and presentation parts live under `lib/features/insights/presentation/`.
- The app theme is registered from `lib/app/theme/app_theme.dart`, which is the canonical theme composition path.
- Import semantic canonical paths directly. Do not add export-only compatibility files when moving a widget or model.

---

## 4. Spacing & Layout Architecture

### 4.1 8pt Grid System (`AppSizes`)

| Token | Size | Application |
|---|---|---|
| `p4` / `xxs` | 4pt | Icon-to-text micro gap |
| `p8` / `xs` | 8pt | Inline chip spacing, small gaps |
| `p12` / `sm` | 12pt | Card vertical inner rhythm |
| `p16` / `md` | 16pt | **Standard screen margin** & primary padding |
| `p20` / `lg` | 20pt | Section separation margin |
| `p24` / `xl` | 24pt | Hero section padding |
| `p32` / `xxl` | 32pt | Modal sheet top margin |

### 4.2 Minimum Touch Targets
* **Shared rule:** Interactive buttons, switches, checkboxes, and chips use a minimum **44×44pt/dp** hit target on both platforms, while preserving their existing action callbacks and Android system-navigation behavior.

---

## 5. API & Integration Contracts

### 5.1 Cloud Function `aiProxy` Contract

#### HTTPS Endpoint:
`POST https://[region]-[project].cloudfunctions.net/aiProxy`

#### Headers:
```http
Authorization: Bearer <Firebase_ID_Token>
Content-Type: application/json
```

#### Request Payload:
```json
{
  "mode": "stream",
  "systemInstruction": "You are GutGood AI...",
  "messages": [
    { "role": "user", "content": "Logged lunch: grilled salmon salad." }
  ],
  "userText": "What should I know about it?",
  "images": [],
  "model": "gpt-4o-mini",
  "usageType": "chat",
  "idempotencyKey": "uuid",
  "timezoneOffset": 330,
  "promptVersion": 1
}
```

#### Response Stream (Server-Sent Events):
```text
data: {"d":"Grilled salmon is rich in Omega-3..."}

data: {"promptVersion":1,"model":"gpt-4o-mini"}

data: [DONE]
```

The Flutter implementation for this contract is `AiProxyClient` in `lib/infrastructure/ai/ai_proxy_client.dart`. It resets truncation/version metadata per request, retries safe transient failures, maps quota/auth errors to typed exceptions, and records the proxy's `promptVersion` and serving model echoes.

---

### 5.2 Open Food Facts API Contract

#### Endpoint:
`GET https://world.openfoodfacts.org/api/v2/product/{barcode}.json`

#### Response Field Mapping:
```json
{
  "status": 1,
  "product": {
    "product_name": "Organic Almond Milk",
    "brands": "Clean Brand",
    "image_front_url": "https://images.openfoodfacts.org/...",
    "nova_group": 1,
    "additives_tags": ["en:e322", "en:e415"],
    "ingredients_text": "Filtered water, organic almonds, sea salt."
  }
}
```

---

### 5.3 RevenueCat Entitlements Integration Contract

```
[User Selects Plan on Paywall]
            │
            ▼
[RevenueCat SDK Purchases Offering]
            │
            ├── SUCCESS ──> Entitlement "gutgood_premium" Active
            │                     │
            │                     ├── Update `PurchaseProvider`
            │                     └── Sync `isPremium: true` to `user_profiles/{uid}`
            │
            └── CANCEL / FAIL ──> Display User Friendly Error Message
```
