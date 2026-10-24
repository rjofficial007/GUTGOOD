part of 'scan_result_widgets.dart';

/// Score explanation and factor presentation components.

class ScanScoreSection extends StatelessWidget {
  const ScanScoreSection({super.key, required this.scanData});
  final ScanResult scanData;

  @override
  Widget build(BuildContext context) {
    final t = context.bentoTheme;
    if (!scanData.scoreAvailable) {
      return Container(
        decoration: BoxDecoration(
          color: t.cardBackground,
          borderRadius: BorderRadius.circular(BentoMetrics.radius.w),
        ),
        padding: EdgeInsets.all(BentoMetrics.padding.w),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'GutGood Score unavailable',
              style: AppTextStyles.resolve(
                AppTextRole.titleSmall,
                weight: AppTextWeight.semibold,
              ).copyWith(color: t.textPrimary),
            ),
            Gap.h6,
            Text(
              scanData.impact.isNotEmpty
                  ? scanData.impact
                  : 'There is not enough reliable nutrition information to calculate a score for this item.',
              style: AppTextStyles.resolve(
                AppTextRole.footnote,
                weight: AppTextWeight.medium,
                height: 1.4,
              ).copyWith(color: t.textSecondary),
            ),
          ],
        ),
      );
    }
    final band = GutScoreBand.fromScore(scanData.score);

    final recomputed = YukaScore.evaluate(
      nutriscore: scanData.nutriscore,
      nutriscoreScore: scanData.nutriscoreScore,
      energyKcal: scanData.nutrients?.calories,
      fiberG: scanData.nutrients?.fiber,
      proteinG: scanData.nutrients?.proteins,
      sugarG: scanData.nutrients?.sugars,
      saltG: scanData.nutrients?.salt,
      saturatedFatG: scanData.nutrients?.saturatedFat,
      additiveConcerns: scanData.additiveConcerns,
      isOrganic: scanData.isOrganic,
      novaGroup: int.tryParse(scanData.novaGroup ?? ''),
      areAdditivesUnreliable:
          scanData.additiveDataReliable == false ||
          (scanData.additiveDataReliable == null && scanData.isBarcodeScan),
      isBeverage: YukaScore.isBeverageCategory(scanData.category),
      isWater: YukaScore.isPlainWater(
        productName: scanData.productName,
        category: scanData.category,
        energyKcal: scanData.nutrients?.calories,
        sugarG: scanData.nutrients?.sugars,
      ),
    );

    final isFoodPhoto = scanData.source?.toUpperCase() == 'FOOD';
    final showBreakdown = recomputed.hasData && !isFoodPhoto;
    final factors = [...recomputed.factors];

    // Ensure the breakdown factors sum up to the actual displayed score
    final diff = scanData.score - recomputed.score;
    if (diff != 0 && showBreakdown) {
      factors.add(
        ScoreFactor(
          label:
              'Difference from current calculation · ${diff > 0 ? '+' : ''}$diff pts',
          delta: diff,
          phrase: 'recorded score differs from the current calculation',
        ),
      );
    }

    // Use the backend AI narrative explanation if provided, otherwise clean up recomputed text.
    var explanation = scanData.impact.isNotEmpty
        ? scanData.impact
        : isFoodPhoto
        ? 'Estimated from the foods identified in this photo.'
        : recomputed.explanation;
    if (explanation.startsWith('Score ')) {
      explanation = explanation.replaceFirst(
        'Score ${recomputed.score} out of 100',
        'Score ${scanData.score} out of 100',
      );
    }

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            band.color.withValues(alpha: 0.14),
            band.color.withValues(alpha: 0.05),
          ],
        ),
        borderRadius: BorderRadius.circular(BentoMetrics.radius.w),
        boxShadow: [
          BoxShadow(
            color: band.color.withValues(alpha: 0.06),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      padding: EdgeInsets.all(BentoMetrics.padding.w),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              SizedBox(
                width: 96.w,
                child: ScoreGauge(
                  score: scanData.score,
                  color: band.color,
                  fontSize: AppTextRole.metricSmall.fontSize,
                ),
              ),
              Gap.w14,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: 8.w,
                            vertical: 3.h,
                          ),
                          decoration: BoxDecoration(
                            color: band.color,
                            borderRadius: BorderRadius.circular(100.r),
                          ),
                          child: Text(
                            band.label,
                            style: AppTextStyles.resolve(
                              AppTextRole.caption,
                              weight: AppTextWeight.bold,
                            ).copyWith(color: Colors.white),
                          ),
                        ),
                        Gap.w6,
                        Text(
                          '${scanData.score}/100',
                          style: AppTextStyles.resolve(
                            AppTextRole.caption,
                            weight: AppTextWeight.bold,
                          ).copyWith(color: band.color),
                        ),
                      ],
                    ),
                    Gap.h6,
                    Text(
                      explanation,
                      style: AppTextStyles.resolve(
                        AppTextRole.footnote,
                        weight: AppTextWeight.medium,
                        height: 1.4,
                      ).copyWith(color: t.textPrimary),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (showBreakdown) ...[
            Gap.h14,
            _WhyScoreExpander(factors: factors, bandColor: band.color),
          ],
        ],
      ),
    );
  }
}

class _WhyScoreExpander extends StatefulWidget {
  const _WhyScoreExpander({required this.factors, required this.bandColor});
  final List<ScoreFactor> factors;
  final Color bandColor;

  @override
  State<_WhyScoreExpander> createState() => _WhyScoreExpanderState();
}

class _WhyScoreExpanderState extends State<_WhyScoreExpander> {
  var _open = false;

  @override
  Widget build(BuildContext context) {
    final t = context.bentoTheme;
    final isCupertino = AppVisualStyle.useCupertinoLook;
    final visual = Container(
      padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
      decoration: BoxDecoration(
        color: widget.bandColor.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10.r),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(AppIcons.chartPie, size: 14.sp, color: widget.bandColor),
          Gap.w6,
          Text(
            AppStrings.whyThisScore,
            style: AppTextStyles.resolve(
              AppTextRole.footnote,
              weight: AppTextWeight.semibold,
              height: 1.2,
            ).copyWith(color: t.textPrimary),
          ),
          Gap.w4,
          AnimatedRotation(
            turns: _open ? 0.5 : 0.0,
            duration: AccessibilityMotion.duration(
              context,
              const Duration(milliseconds: 200),
            ),
            child: Icon(
              Icons.keyboard_arrow_down_rounded,
              size: 20.sp,
              color: t.textSecondary,
            ),
          ),
        ],
      ),
    );
    return Column(
      children: [
        Semantics(
          button: true,
          label: AppStrings.whyThisScore,
          expanded: _open,
          onTap: () => setState(() => _open = !_open),
          excludeSemantics: true,
          child: InkWell(
            onTap: () => setState(() => _open = !_open),
            borderRadius: BorderRadius.circular(10.r),
            child: isCupertino
                ? SizedBox(height: 44, child: Center(child: visual))
                : visual,
          ),
        ),
        if (_open) ...[
          Gap.h10,
          Container(
            padding: EdgeInsets.all(14.w),
            decoration: BoxDecoration(
              color: t.cardBackground,
              borderRadius: BorderRadius.circular(16.r),
              border: Border.all(color: t.border.withValues(alpha: 0.45)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var index = 0; index < widget.factors.length; index++) ...[
                  if (index > 0) Gap.h10,
                  _ScoreFactorRow(factor: widget.factors[index]),
                ],
                Gap.h12,
                Divider(color: t.border.withValues(alpha: 0.4), height: 1),
                Gap.h10,
                Text(
                  AppStrings.scoreFootnote,
                  style: AppTextStyles.resolve(
                    AppTextRole.caption,
                    weight: AppTextWeight.regular,
                    height: 1.35,
                  ).copyWith(color: t.textSecondary),
                  textAlign: TextAlign.start,
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _ScoreFactorRow extends StatelessWidget {
  const _ScoreFactorRow({required this.factor});
  final ScoreFactor factor;

  @override
  Widget build(BuildContext context) {
    final t = context.bentoTheme;
    final isPos = factor.isPositive;
    final color = isPos ? t.positive : t.negative;
    final labelParts = factor.label.split(' · ');
    final title = labelParts.first;
    final detail = labelParts.skip(1).join(' • ');
    return Padding(
      padding: EdgeInsets.zero,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 22.w,
            height: 22.w,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(
              isPos ? AppIcons.plus : AppIcons.minus,
              size: 12.sp,
              color: color,
            ),
          ),
          Gap.w10,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTextStyles.resolve(
                    AppTextRole.footnote,
                    weight: AppTextWeight.semibold,
                    height: 1.25,
                  ).copyWith(color: t.textPrimary),
                ),
                if (detail.isNotEmpty) ...[
                  Gap.h2,
                  Text(
                    detail,
                    style: AppTextStyles.resolve(
                      AppTextRole.caption,
                      weight: AppTextWeight.regular,
                      height: 1.3,
                    ).copyWith(color: t.textSecondary),
                  ),
                ],
              ],
            ),
          ),
          Gap.w8,
          Container(
            padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8.r),
            ),
            child: Text(
              '${isPos ? '+' : ''}${factor.delta}',
              style: AppTextStyles.resolve(
                AppTextRole.caption,
                weight: AppTextWeight.bold,
              ).copyWith(color: color),
            ),
          ),
        ],
      ),
    );
  }
}

/// 🌟 Section 3: Quick-signal metric cards (Gut Impact, NOVA, Gut Barrier, Processing).
