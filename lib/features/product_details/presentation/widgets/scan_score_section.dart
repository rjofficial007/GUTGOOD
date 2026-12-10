part of 'scan_result_widgets.dart';

/// Score explanation and factor presentation components.

class ScanScoreSection extends StatelessWidget {
  const ScanScoreSection({super.key, required this.scanData});
  final ScanResult scanData;

  @override
  Widget build(BuildContext context) {
    final t = context.bentoTheme;
    if (!scanData.scoreAvailable) return const SizedBox.shrink();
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
      areAdditivesUnreliable: scanData.additiveDataReliable == false || (scanData.additiveDataReliable == null && scanData.isBarcodeScan),
      isBeverage: YukaScore.isBeverageCategory('${scanData.foodType} ${scanData.category ?? ''}'),
      isWater: YukaScore.isPlainWater(
        productName: scanData.productName,
        category: '${scanData.foodType} ${scanData.category ?? ''}',
        energyKcal: scanData.nutrients?.calories,
        sugarG: scanData.nutrients?.sugars,
      ),
    );

    final isFoodPhoto = scanData.source?.toUpperCase() == 'FOOD';
    final factors = _buildNormalizedFactors(scanData, recomputed);

    // Use the backend AI narrative explanation if provided, otherwise clean up recomputed text.
    var explanation = scanData.impact.isNotEmpty
        ? scanData.impact
        : isFoodPhoto
        ? 'Based on the foods shown in this photo.'
        : recomputed.explanation;
    if (explanation.startsWith('Score ')) {
      explanation = explanation.replaceFirst('Score ${recomputed.score} out of 100', 'Score ${scanData.score} out of 100');
    }

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [band.color.withValues(alpha: 0.14), band.color.withValues(alpha: 0.05)]),
        borderRadius: BorderRadius.circular(BentoMetrics.radius.w),
        boxShadow: [BoxShadow(color: band.color.withValues(alpha: 0.06), blurRadius: 16, offset: const Offset(0, 4))],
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
                child: ScoreGauge(score: scanData.score, color: band.color, fontSize: AppTextRole.metricSmall.fontSize),
              ),
              Gap.w14,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.h),
                          decoration: BoxDecoration(color: band.color, borderRadius: BorderRadius.circular(100.r)),
                          child: Text(
                            band.label,
                            style: AppTextStyles.resolve(AppTextRole.caption, weight: AppTextWeight.bold).copyWith(color: Colors.white),
                          ),
                        ),
                        Gap.w6,
                        Text(
                          '${scanData.score}/100',
                          style: AppTextStyles.resolve(AppTextRole.caption, weight: AppTextWeight.bold).copyWith(color: band.color),
                        ),
                      ],
                    ),
                    Gap.h6,
                    Text(
                      explanation,
                      style: AppTextStyles.resolve(AppTextRole.footnote, weight: AppTextWeight.medium, height: 1.4).copyWith(color: t.textPrimary),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (factors.isNotEmpty) ...[Gap.h14, _WhyScoreExpander(factors: factors, bandColor: band.color)],
        ],
      ),
    );
  }

  static List<ScoreFactor> _buildNormalizedFactors(ScanResult scanData, YukaScoreBreakdown recomputed) {
    final targetScore = scanData.score.clamp(0, 100);
    final novaGroupInt = int.tryParse(scanData.novaGroup ?? '');
    final isOrganic = scanData.isOrganic == true;
    final concerns = scanData.additiveConcerns;

    // Detect sensitivity / allergen conflicts
    final allergenList = parseAllergenItems(scanData.allergens);
    final flaggedList = scanData.flaggedIngredients;
    final sensitivityConflicts = {...allergenList, ...flaggedList}.where((s) => s.trim().isNotEmpty).toList();

    // Fallback keyword matching for vision scans where allergens was omitted in AI JSON
    if (sensitivityConflicts.isEmpty && scanData.impactType == ImpactType.negative) {
      final textLower = '${scanData.productName} ${scanData.ingredients.map((i) => i.name).join(" ")}'.toLowerCase();
      if (textLower.contains('egg')) {
        sensitivityConflicts.add('Eggs');
      }
      if (textLower.contains('fish') || textLower.contains('sardine') || textLower.contains('salmon') || textLower.contains('tuna') || textLower.contains('cod')) {
        sensitivityConflicts.add('Fish');
      }
      if (textLower.contains('shrimp') ||
          textLower.contains('mussel') ||
          textLower.contains('squid') ||
          textLower.contains('shellfish') ||
          textLower.contains('crab') ||
          textLower.contains('lobster')) {
        sensitivityConflicts.add('Shellfish');
      }
      if (textLower.contains('milk') || textLower.contains('cheese') || textLower.contains('butter') || textLower.contains('dairy') || textLower.contains('cream') || textLower.contains('yogurt')) {
        sensitivityConflicts.add('Dairy');
      }
      if (textLower.contains('gluten') || textLower.contains('wheat') || textLower.contains('bread') || textLower.contains('crust') || textLower.contains('pasta')) {
        sensitivityConflicts.add('Gluten');
      }
      if (textLower.contains('peanut')) {
        sensitivityConflicts.add('Peanuts');
      }
      if (textLower.contains('cashew') || textLower.contains('almond') || textLower.contains('walnut') || textLower.contains('hazelnut')) {
        sensitivityConflicts.add('Tree Nuts');
      }
      if (textLower.contains('soy') || textLower.contains('tofu') || textLower.contains('edamame')) {
        sensitivityConflicts.add('Soy');
      }
    }

    final applySensitivityPenalty = AppConfigData.penalizeScoreForSensitivities;
    final hasConflict = sensitivityConflicts.isNotEmpty;
    final sensitivityPenalty = (hasConflict && applySensitivityPenalty) ? 20 : 0;

    // Food's intrinsic score before sensitivity penalty
    final baseNutritionalScore = (targetScore + sensitivityPenalty).clamp(0, 100);

    // Pillar 1: Degree of Processing (Max 10)
    final processingPts = (YukaScore.processingSubscore(novaGroupInt, isOrganic) * YukaScore.processingWeight / 100).round().clamp(0, YukaScore.processingWeight);

    // Pillar 2: Additives & Risk (Max 30)
    int additivePts;
    final isAdditiveUnreliable =
        scanData.additiveDataReliable == false || (scanData.additiveDataReliable == null && (scanData.isBarcodeScan || novaGroupInt == 4 || scanData.impactType == ImpactType.negative));

    if (isAdditiveUnreliable && concerns.isEmpty) {
      additivePts = 15;
    } else if (concerns.isEmpty) {
      additivePts = YukaScore.additiveWeight;
    } else {
      additivePts = (YukaScore.additiveSubscore(concerns) * YukaScore.additiveWeight / 100).round().clamp(0, YukaScore.additiveWeight);
    }

    // Pillar 3: Nutritional Quality (Max 60)
    var nutritionPts = baseNutritionalScore - additivePts - processingPts;
    if (nutritionPts < 0) {
      final excessDeduction = -nutritionPts;
      nutritionPts = 0;
      additivePts = (additivePts - excessDeduction).clamp(0, YukaScore.additiveWeight);
    } else if (nutritionPts > YukaScore.nutritionWeight) {
      final surplus = nutritionPts - YukaScore.nutritionWeight;
      nutritionPts = YukaScore.nutritionWeight;
      if (additivePts < YukaScore.additiveWeight) {
        additivePts = (additivePts + surplus).clamp(0, YukaScore.additiveWeight);
      }
    }

    final factors = <ScoreFactor>[];

    // Factor 1: Sensitivity Conflict (if active and enabled)
    if (hasConflict && applySensitivityPenalty) {
      final conflictNames = sensitivityConflicts.isNotEmpty ? sensitivityConflicts.join(', ') : 'Sensitivity';
      factors.add(
        ScoreFactor(label: 'Sensitivity Conflict · $conflictNames flagged • active profile conflict', delta: -sensitivityPenalty, phrase: '$conflictNames conflicts with active profile sensitivities'),
      );
    }

    // Factor 2: Nutritional Quality
    final String nutritionSummary;
    if (recomputed.grade != null) {
      nutritionSummary = 'Nutri-Score ${recomputed.grade!.letter} • $nutritionPts/${YukaScore.nutritionWeight} pts';
    } else {
      final concernsList = <String>[];
      if (scanData.nutrientLevels?.sugars == 'high') concernsList.add('high sugar');
      if (scanData.nutrientLevels?.saturatedFat == 'high') concernsList.add('high saturated fat');
      if (scanData.nutrientLevels?.salt == 'high') concernsList.add('high sodium');
      final note = concernsList.isNotEmpty ? concernsList.join(', ') : 'macro composition';
      nutritionSummary = '$note • $nutritionPts/${YukaScore.nutritionWeight} pts';
    }

    factors.add(ScoreFactor(label: 'Nutritional Quality · $nutritionSummary', delta: nutritionPts, phrase: 'nutrient density and calorie balance'));

    // Factor 3: Additives & Risk
    final String additiveSummary;
    if (concerns.isEmpty) {
      if (isAdditiveUnreliable) {
        additiveSummary = 'standard ingredients • $additivePts/${YukaScore.additiveWeight} pts';
      } else {
        additiveSummary = 'no high-risk additives • $additivePts/${YukaScore.additiveWeight} pts';
      }
    } else {
      final highCount = concerns.where((c) => c.level == AdditiveConcernLevel.higher).length;
      final modCount = concerns.where((c) => c.level == AdditiveConcernLevel.moderate).length;
      final summaryParts = <String>[];
      if (highCount > 0) summaryParts.add('$highCount high-concern');
      if (modCount > 0) summaryParts.add('$modCount moderate');
      final desc = summaryParts.isNotEmpty ? summaryParts.join(', ') : '${concerns.length} additives';
      additiveSummary = '$desc • $additivePts/${YukaScore.additiveWeight} pts';
    }

    factors.add(ScoreFactor(label: 'Additives & Quality · $additiveSummary', delta: additivePts, phrase: concerns.isEmpty ? 'no harmful additives detected' : '${concerns.length} additives flagged'));

    // Factor 4: Degree of Processing
    final novaName = novaGroupInt == 1
        ? 'NOVA 1 • Unprocessed whole food'
        : novaGroupInt == 2
        ? 'NOVA 2 • Lightly processed'
        : novaGroupInt == 3
        ? 'NOVA 3 • Processed'
        : novaGroupInt == 4
        ? 'NOVA 4 • Ultra-processed'
        : 'Lightly processed';
    final processingSummary = '$novaName • $processingPts/${YukaScore.processingWeight} pts';

    factors.add(
      ScoreFactor(
        label: 'Degree of Processing · $processingSummary',
        delta: processingPts,
        phrase: novaGroupInt == 1
            ? 'unprocessed whole ingredients'
            : novaGroupInt == 4
            ? 'ultra-processed food'
            : 'ingredient processing level',
      ),
    );

    return factors;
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
      decoration: BoxDecoration(color: widget.bandColor.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(10.r)),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(AppIcons.chartPie, size: 14.sp, color: widget.bandColor),
          Gap.w6,
          Text(
            AppStrings.whyThisScore,
            style: AppTextStyles.resolve(AppTextRole.footnote, weight: AppTextWeight.semibold, height: 1.2).copyWith(color: t.textPrimary),
          ),
          Gap.w4,
          AnimatedRotation(
            turns: _open ? 0.5 : 0.0,
            duration: AccessibilityMotion.duration(context, const Duration(milliseconds: 200)),
            child: Icon(AppIcons.keyboardArrowDown, size: 20.sp, color: t.textSecondary),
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
            child: isCupertino ? SizedBox(height: 44, child: Center(child: visual)) : visual,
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
                for (var index = 0; index < widget.factors.length; index++) ...[if (index > 0) Gap.h10, _ScoreFactorRow(factor: widget.factors[index])],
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
            decoration: BoxDecoration(color: color.withValues(alpha: 0.12), shape: BoxShape.circle),
            child: Icon(isPos ? AppIcons.plus : AppIcons.minus, size: 12.sp, color: color),
          ),
          Gap.w10,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTextStyles.resolve(AppTextRole.footnote, weight: AppTextWeight.semibold, height: 1.25).copyWith(color: t.textPrimary),
                ),
                if (detail.isNotEmpty) ...[
                  Gap.h2,
                  Text(
                    detail,
                    style: AppTextStyles.resolve(AppTextRole.caption, weight: AppTextWeight.regular, height: 1.3).copyWith(color: t.textSecondary),
                  ),
                ],
              ],
            ),
          ),
          Gap.w8,
          Container(
            padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
            decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(8.r)),
            child: Text(
              '${isPos ? '+' : ''}${factor.delta}',
              style: AppTextStyles.resolve(AppTextRole.caption, weight: AppTextWeight.bold).copyWith(color: color),
            ),
          ),
        ],
      ),
    );
  }
}

/// 🌟 Section 3: Quick-signal metric cards (Gut Impact, NOVA, Gut Barrier, Processing).
