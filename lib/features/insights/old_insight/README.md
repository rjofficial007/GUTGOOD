# Archived Insights UI

This folder contains Insights presentation features that are not part of the
current Insights experience. They are kept here for possible reuse and are not
registered in the app router.

Archived code includes the former tabbed feed (Patterns, Food Impact, and
Weekly Recap), its loading and score-sheet UI, the Bento/Gen Z experiment,
legacy detail pages, and the former full-screen Better Swaps flow. Their
related widget tests, including the old Arc Pattern Card, are in
`test/features/insights/old_insight/`. Route builders are kept in
`old_insight_routes.dart` and are not registered by the main app router. Reuse
them by adding `OldInsightRoutes.insightBranch` or
`OldInsightRoutes.profileBranch` to the corresponding shell branch.

The active GutGood Score, score breakdown, personalized observations, inline
Better Food Swaps, data models, scoring logic, repositories, and use cases stay
in their existing locations.

Legacy-only notifier APIs (AI interpretation controls, pattern-generation
debug reports, and experiment loading/check-in actions) live in the
`presentation/providers/legacy_insights_notifier.dart` library part. The active
dashboard does not start experiment reads or subscriptions. Archived screens
can opt in by calling `loadActiveExperiment()` or `watchActiveExperiment()`.
