part of 'scan_result_widgets.dart';

/// Cycle Sync insight card shown on the scan result screen.
///
/// Renders a **rich layout** (v2) when [CycleInsight.isRichInsight] is true —
/// i.e. the scan was produced by the updated Cycle Sync nutrition engine and
/// includes statusBadge, headline, pairings, and gutGoodTake.
///
/// Falls back to the **compact layout** (v1) for legacy saved scans that only
/// carry a phase name and a short description.
class CycleInsightSection extends StatelessWidget {
  const CycleInsightSection({super.key, required this.insight});
  final CycleInsight insight;

  @override
  Widget build(BuildContext context) => insight.isRichInsight ? _RichCycleInsightCard(insight: insight) : _CompactCycleInsightCard(insight: insight);
}

// ---------------------------------------------------------------------------
// RICH LAYOUT (v2) — statusBadge · headline · nutrient insight · pairings · take
// ---------------------------------------------------------------------------

class _RichCycleInsightCard extends StatelessWidget {
  const _RichCycleInsightCard({required this.insight});
  final CycleInsight insight;

  @override
  Widget build(BuildContext context) {
    final t = context.bentoTheme;
    final palette = t.bento(BentoTone.pink);
    final pairings = insight.pairings ?? [];

    return DecoratedBox(
      decoration: BoxDecoration(gradient: palette.gradient, borderRadius: BorderRadius.circular(22.w)),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22.w),
        child: Stack(
          children: [
            // Decorative background illustration
            Positioned(
              right: 4.w,
              top: 4.w,
              child: ExcludeSemantics(
                child: Opacity(
                  opacity: 0.25,
                  child: Image.asset(AppAssets.cycleSync, width: 72.w, fit: BoxFit.contain, alignment: Alignment.topRight),
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.all(16.w),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ── Header row: icon + phase + status badge ──
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Container(
                        width: 54.w,
                        height: 54.w,
                        decoration: BoxDecoration(color: palette.tagBackground, shape: BoxShape.rectangle, borderRadius: const BorderRadius.all(Radius.circular(12))),
                        alignment: Alignment.center,
                        child: Image.asset(AppAssets.cycleSyncWoman, width: 38.w, height: 38.w, fit: BoxFit.contain),
                      ),
                      Gap.w12,
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'CYCLE SYNC',
                              style: AppTextStyles.resolve(AppTextRole.caption, weight: AppTextWeight.bold, height: 1.1).copyWith(color: palette.footForeground, fontSize: 10.sp, letterSpacing: 1.0),
                            ),
                            Gap.h2,
                            if (insight.phase.trim().isNotEmpty && insight.phase.toLowerCase() != 'unknown')
                              Text(
                                insight.phase.trim(),
                                style: AppTextStyles.resolve(AppTextRole.bodySmall, weight: AppTextWeight.bold, height: 1.25).copyWith(color: t.textPrimary, fontSize: 16.sp),
                              ),
                            if (insight.statusBadge != null) ...[Gap.h3, _StatusBadgeChip(label: insight.statusBadge!, palette: palette)],
                          ],
                        ),
                      ),
                    ],
                  ),

                  // ── Headline ──
                  if (insight.headline != null) ...[
                    Gap.h12,
                    Text(
                      insight.headline!.trim(),
                      softWrap: true,
                      style: AppTextStyles.resolve(AppTextRole.bodySmall, weight: AppTextWeight.bold, height: 1.35).copyWith(color: t.textPrimary, fontSize: 16.sp),
                    ),
                  ],

                  // ── Nutrient insight (description) ──
                  if (insight.description.trim().isNotEmpty) ...[
                    Gap.h8,
                    Text(
                      insight.description.trim(),
                      softWrap: true,
                      style: AppTextStyles.resolve(AppTextRole.caption, weight: AppTextWeight.medium, height: 1.45).copyWith(color: t.textSecondary, fontSize: 14.sp),
                    ),
                  ],

                  // ── Pairings ──
                  if (pairings.isNotEmpty) ...[Gap.h12, _PairingsSection(pairings: pairings, palette: palette, theme: t)],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Pill chip showing one of the four status badge values.
class _StatusBadgeChip extends StatelessWidget {
  const _StatusBadgeChip({required this.label, required this.palette});
  final String label;
  final BentoPalette palette;

  @override
  Widget build(BuildContext context) => Text(
    label,
    style: AppTextStyles.resolve(AppTextRole.caption, weight: AppTextWeight.semibold, height: 1.2).copyWith(color: palette.footForeground, fontSize: 13.5.sp),
  );
}

/// 2–4 pairing rows, each with food name, nutrient label, and reason.
class _PairingsSection extends StatelessWidget {
  const _PairingsSection({required this.pairings, required this.palette, required this.theme});
  final List<CyclePairing> pairings;
  final BentoPalette palette;
  final InsightBentoTheme theme;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        'Try pairing with',
        style: AppTextStyles.resolve(AppTextRole.caption, weight: AppTextWeight.bold, height: 1.2).copyWith(color: theme.textPrimary, fontSize: 14.5.sp),
      ),
      Gap.h6,
      ...pairings.map((p) => _PairingRow(pairing: p, palette: palette, theme: theme)),
    ],
  );
}

class _PairingRow extends StatelessWidget {
  const _PairingRow({required this.pairing, required this.palette, required this.theme});
  final CyclePairing pairing;
  final BentoPalette palette;
  final InsightBentoTheme theme;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: 6.w),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.only(top: 4.w),
          child: Container(
            width: 5.w,
            height: 5.w,
            margin: EdgeInsets.only(top: 6.w),
            decoration: BoxDecoration(color: palette.footForeground, shape: BoxShape.circle),
          ),
        ),
        Gap.w8,
        Expanded(
          child: Text.rich(
            TextSpan(
              style: AppTextStyles.resolve(AppTextRole.caption, weight: AppTextWeight.medium, height: 1.45).copyWith(color: theme.textSecondary, fontSize: 14.5.sp),
              children: [
                TextSpan(
                  text: pairing.food.trim(),
                  style: AppTextStyles.resolve(AppTextRole.caption, weight: AppTextWeight.bold, height: 1.45).copyWith(color: theme.textSecondary, fontSize: 14.5.sp),
                ),
                if (pairing.nutrient.trim().isNotEmpty) TextSpan(text: ' — ${pairing.nutrient.trim()}'),
                if (pairing.reason.trim().isNotEmpty) TextSpan(text: '. ${pairing.reason.trim()}'),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}

// ---------------------------------------------------------------------------
// COMPACT LAYOUT (v1) — legacy saved scans with only phase + description
// ---------------------------------------------------------------------------

class _CompactCycleInsightCard extends StatelessWidget {
  const _CompactCycleInsightCard({required this.insight});
  final CycleInsight insight;

  @override
  Widget build(BuildContext context) {
    final t = context.bentoTheme;
    final palette = t.bento(BentoTone.pink);
    final hasKnownPhase = insight.phase.trim().isNotEmpty && insight.phase.trim().toLowerCase() != 'unknown';
    final hasDescription = insight.description.trim().isNotEmpty;

    return Container(
      constraints: BoxConstraints(minHeight: 100.w),
      decoration: BoxDecoration(gradient: palette.gradient, borderRadius: BorderRadius.circular(22.w)),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22.w),
        child: Stack(
          alignment: Alignment.centerLeft,
          children: [
            Positioned(
              right: 4.w,
              top: 4.w,
              bottom: 4.w,
              child: ExcludeSemantics(
                child: Opacity(
                  opacity: 0.4,
                  child: Image.asset(AppAssets.cycleSync, width: 68.w, fit: BoxFit.contain, alignment: Alignment.centerRight),
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 12.w),
              child: Row(
                children: [
                  Container(
                    width: 42.w,
                    height: 42.w,
                    decoration: BoxDecoration(color: palette.tagBackground, shape: BoxShape.circle),
                    alignment: Alignment.center,
                    child: Icon(AppIcons.flower, size: 22.w, color: palette.footForeground),
                  ),
                  Gap.w12,
                  Expanded(
                    child: Padding(
                      // Reserve space for the decorative plant while allowing
                      // dynamic descriptions to wrap and grow the card.
                      padding: EdgeInsets.only(right: 42.w),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (hasKnownPhase) ...[
                            Gap.h2,
                            Text(
                              insight.phase.trim(),
                              softWrap: true,
                              style: AppTextStyles.resolve(AppTextRole.bodySmall, weight: AppTextWeight.bold, height: 1.2).copyWith(color: t.textPrimary),
                            ),
                          ],
                          if (hasDescription) ...[
                            if (hasKnownPhase) Gap.h3,
                            Text(
                              insight.description.trim(),
                              softWrap: true,
                              style: AppTextStyles.resolve(AppTextRole.caption, weight: AppTextWeight.medium, height: 1.35).copyWith(color: t.textSecondary),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
