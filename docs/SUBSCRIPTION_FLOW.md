# Subscription and Premium Access

This guide documents how GutGood currently loads subscription plans, checks
Premium access, applies free AI limits, and updates status when a subscription
changes or expires.

## Overview

RevenueCat is the app's on-device subscription SDK. The app reads RevenueCat's
active entitlements and mirrors the resulting Premium flag to local preferences
and the user's Firestore profile. The AI proxy reads the Firestore profile when
deciding whether to enforce free usage limits.

```text
App startup ──> RevenueCat entitlement check ──> local is_premium
                       │
                       └───────────────────────> user_profiles/{uid}
                                                    isPremium / subscriptionStatus

AI request ──> aiProxy ──> profile Premium flag ──> skip or consume free quota
```

## Purchase flow

1. `SplashScreen` initializes `PurchaseService` during app startup.
2. `PurchaseServiceImpl` configures RevenueCat, fetches customer information,
   and checks whether any entitlement is active.
3. The paywall loads packages from the RevenueCat offering named
   `premium_offering`. It selects the annual package by default when available;
   otherwise it selects the first available package.
4. When the user purchases or restores, the app checks the returned customer
   information. The current implementation treats any active entitlement as
   Premium; it does not check a specific entitlement identifier.
5. The app writes the status locally and mirrors it to Firestore. The paywall
   closes after a successful purchase or restore.

Relevant code:

- `lib/infrastructure/payments/purchase_service.dart`
- `lib/features/auth/presentation/providers/purchase_provider.dart`
- `lib/features/auth/presentation/pages/paywall_screen.dart`
- `lib/features/onboarding/presentation/pages/onboarding_screen.dart`

## Where status is stored

| Location | Fields | Purpose |
|---|---|---|
| Shared preferences | `is_premium` | Fast local Premium read. |
| Firestore `user_profiles/{uid}` | `isPremium`, `subscriptionStatus`, `updatedAt` | Cross-screen/profile state and the AI proxy's Premium check. `subscriptionStatus` is `premium` or `free`. |
| RevenueCat customer info | Active entitlements | On-device subscription source used by the app. |

The RevenueCat app user is linked to the Firebase user ID by the auth
repository when a registered user signs in. Guests use the RevenueCat anonymous
identity until they sign in.

## Startup reconciliation and expiration

At startup, `PurchaseService` tracks whether RevenueCat successfully resolved
the current entitlement. If it did, the app syncs the result to local
preferences and, once the profile is available, writes the same result to
Firestore. The sync writes `false` as well as `true`, so an expired entitlement
can clear a stale Premium flag even when the service started with an in-memory
value of `false`.

If the RevenueCat check fails or cannot complete, the app does not overwrite the
last known status with `false`. This avoids removing access because of a
temporary store or network error; the next successful startup check can
reconcile it.

While the app is running, the RevenueCat customer-info listener reports status
changes. `PurchaseProvider` mirrors changed status to local preferences and
Firestore. When RevenueCat reports no active entitlement, the account returns
to Free and free AI limits apply. Existing saved data and cached results are
not deleted by this status change.

The app does not separately interpret a cancellation date. Access follows
RevenueCat's active-entitlement result: if a canceled subscription remains
active through its paid period, GutGood continues to treat it as Premium until
RevenueCat reports it inactive.

Relevant code:

- `lib/features/splash/presentation/pages/splash_screen.dart`
- `lib/infrastructure/payments/purchase_service.dart`
- `lib/features/auth/presentation/providers/purchase_provider.dart`
- `lib/infrastructure/firebase/firestore/auth_firestore_service.dart`

## Free AI limits

The Flutter usage service provides an early check so the app can show the
appropriate sign-in or paywall UI before a request. The `aiProxy` Cloud
Function performs the authoritative quota check and increments usage in a
Firestore transaction.

| Account | Chat | Scan | System AI requests |
|---|---:|---:|---:|
| Registered Free | 5 per day | 3 per day | 20 per day |
| Guest Free | 2 total | 2 total | 10 total |
| Premium | No configured action limit | No configured action limit | No configured action limit |

Guest quotas use lifetime counters. Registered quotas use daily usage
documents. System requests cover app AI operations that are not counted as a
user chat or scan; the client reserves some system capacity for background
summaries. The server also records token usage, but token counts are not
currently used as the free-tier gate.

When a registered Free user reaches a limit, the app presents the paywall.
When a guest reaches a limit, the app asks them to create or connect an
account. Successful retries use idempotency keys to avoid double-counting.

Relevant code:

- `lib/features/auth/data/services/usage_service.dart`
- `lib/features/auth/presentation/utils/quota_guard.dart`
- `functions/src/config.ts`
- `functions/src/usage.ts`
- `functions/src/ai_proxy.ts`

## Debug Premium switch

The Profile debug tools include a Premium switch so the UI and Premium paths
can be exercised without a store purchase. In debug builds, this choice is
stored separately as `premium_debug_override`; startup reapplies it after the
RevenueCat check. The same switch and persistent override are enabled in
release builds during the current internal testing phase, so no special build
command is needed. RevenueCat updates do not replace the saved override. A
successful purchase or restore clears it and returns access to the real store
entitlement. This is test behavior, not a store entitlement.

Before publishing builds to users, disable `PremiumTestConfig.isEnabled` in
`lib/core/constants/premium_test_config.dart` and clear any test-granted Premium
flags from user profiles. The selected test status is mirrored to Firestore,
and the AI proxy uses that profile flag for Premium quota decisions; turning
off the local override does not remove previously written profile values.

## Current limitations

- There is no server-side RevenueCat webhook or entitlement verification. The
  AI proxy trusts `isPremium` / `subscriptionStatus` mirrored to Firestore.
  This is a soft paywall, not a security boundary; a client that can write its
  profile can potentially grant itself Premium. This is recorded as decision
  R1 in `docs/3_security_and_access.md`.
- The current `PurchaseServiceImpl` has an empty Google Play API key, so
  RevenueCat purchases are not configured for Android in this codebase.
- If Firestore cannot accept a status update, the app logs the failure and can
  retry on a later startup after RevenueCat resolves the entitlement.

## Source of truth for limits

The server values in `functions/src/config.ts` enforce AI limits. The client
constants in `lib/features/auth/data/services/usage_service.dart` are an early
UX check and should be kept aligned with the server configuration when limits
change.
