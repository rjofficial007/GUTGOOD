part of 'scan_summary_sheet.dart';

/// Scan summary sheet state and composition.

class ScanSummarySheet extends StatefulWidget {
  const ScanSummarySheet({super.key, required this.product, this.capturedImage});
  final OffProduct product;
  final Uint8List? capturedImage;

  @override
  State<ScanSummarySheet> createState() => _ScanSummarySheetState();
}

class _ScanSummarySheetState extends State<ScanSummarySheet> {
  ScanResult? _analyzedResult;
  late final String _analysisRequestId = const Uuid().v4();

  ScanResult get _headerScanData {
    if (_analyzedResult != null) return _analyzedResult!;

    final p = widget.product;
    final breakdown = p.yukaBreakdown;
    final score = breakdown.score;
    final band = breakdown.scoreAvailable ? GutScoreBand.fromScore(score) : null;
    final impactType = band == null
        ? ImpactType.neutral
        : (band == GutScoreBand.excellent || band == GutScoreBand.great)
        ? ImpactType.positive
        : (band == GutScoreBand.good || band == GutScoreBand.fair
              ? ImpactType.neutral
              : ImpactType.negative);

    return ScanResult(
      productName: p.productName,
      brand: p.brand ?? 'GutGood',
      score: score,
      scoreAvailable: breakdown.scoreAvailable,
      scoreEstimated: breakdown.scoreEstimated,
      impactType: impactType,
      impact: breakdown.scoreAvailable
          ? 'Product from Open Food Facts Database'
          : breakdown.explanation,
      category: p.categoryTag ?? 'food',
      imageUrl: p.imageUrl,
      nutriscore: p.nutriscore,
      novaGroup: p.novaGroup?.toString(),
      createdAt: DateTime.now(),
    );
  }

  /// All nutrient figures in the Positives/Negatives sections come from OFF's
  /// per-100 g values (`Nutriments.getValue(..., PerSize.oneHundredGrams)`),
  /// so we always label that basis explicitly (100 ml for beverages).
  String get _perBasisLabel => widget.product.nutrientDataPer == '100ml' ? '100 ml' : '100 g';

  @override
  Widget build(BuildContext context) {
    final scheme = context.appColorScheme;
    final isAnalyzed = _analyzedResult != null;

    return LayoutBuilder(
      builder: (context, constraints) {
        // The collapsed sheet should fit the handle, image, and product
        // summary only. Calculate its extent from the available sheet height
        // so it stays compact across device sizes; the remaining content stays
        // in the same scroll view and appears when the user drags the sheet up.
        final availableHeight = constraints.maxHeight.isFinite ? constraints.maxHeight : MediaQuery.sizeOf(context).height;
        final compactHeight = 196.h;
        final compactExtent = (compactHeight / availableHeight).clamp(0.2, 0.5).toDouble();

        return DraggableScrollableSheet(
          initialChildSize: compactExtent,
          minChildSize: compactExtent,
          maxChildSize: 0.92,
          snap: true,
          shouldCloseOnMinExtent: false,
          expand: false,
          builder: (context, scrollController) => DecoratedBox(
            decoration: BoxDecoration(
              color: scheme.cardBackground,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
              boxShadow: const [BoxShadow(color: AppPalette.scrim, blurRadius: 20, offset: Offset(0, -5))],
            ),
            child: Column(
              children: [
                // Top Bar with Drag Handle & Close Button
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 12, 4),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      // Drag Handle Bar
                      Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(color: scheme.borderSubtle, borderRadius: BorderRadius.circular(2)),
                      ),

                      // Explicit Close Button
                      Align(
                        alignment: Alignment.centerRight,
                        child: IconButton(
                          onPressed: () {
                            if (Navigator.canPop(context)) {
                              Navigator.pop(context);
                            }
                          },
                          icon: Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: scheme.elevatedSurface,
                              shape: BoxShape.circle,
                              border: Border.all(color: scheme.borderSubtle),
                            ),
                            child: Icon(Icons.close_rounded, size: 18.sp, color: scheme.textPrimary),
                          ),
                          tooltip: 'Close Summary',
                          splashRadius: 20,
                        ),
                      ),
                    ],
                  ),
                ),

                Expanded(
                  child: ListView(
                    controller: scrollController,
                    physics: const ClampingScrollPhysics(),
                    padding: EdgeInsets.fromLTRB(AppSizes.p20, 0, AppSizes.p20, AppSizes.p24),
                    children: [
                      // 1. Header (Image + Name + Score)
                      _buildHeader(context),

                      Gap.h24,

                      // 2. Intelligence Result
                      if (isAnalyzed) ...[_buildAnalyzedContent(context), Gap.h24],

                      // 3. Positives Section (all figures are per 100 g)
                      _buildFactorSection(context, title: AppStrings.positivesLabel, subtitle: 'per $_perBasisLabel', factors: _getPositives(context)),

                      Gap.h24,

                      // 4. Negatives Section (all figures are per 100 g)
                      _buildFactorSection(context, title: AppStrings.negativesLabel, subtitle: 'per $_perBasisLabel', factors: _getNegatives(context)),

                      Gap.h24,

                      // 5. Full OFF fact sheet — expandable sections, shown only
                      // for data that actually exists on the product.
                      ScanProductDetails(product: widget.product),

                      Gap.h24,

                      // 6. Action CTA Button
                      _buildActionButton(context),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildHeader(BuildContext context) {
    final scheme = context.appColorScheme;
    final scanData = _headerScanData;
    final band = GutScoreBand.fromScore(
      scanData.scoreAvailable ? scanData.score : 50,
    );

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Product Image
        Hero(
          tag: 'product_image_${scanData.productName}',
          child: Container(
            width: 80.w,
            height: 120.h,
            decoration: BoxDecoration(color: scheme.elevatedSurface, borderRadius: BorderRadius.circular(12)),
            child: (widget.product.imageUrl != null && widget.product.imageUrl!.isNotEmpty)
                ? Image.network(
                    widget.product.imageUrl!,
                    fit: BoxFit.contain,
                    errorBuilder: (_, _, _) => Icon(AppIcons.package, size: 32.sp, color: scheme.textMuted),
                  )
                : Icon(AppIcons.package, size: 32.sp, color: scheme.textMuted),
          ),
        ),
        Gap.w20,
        // Product Info
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                scanData.productName,
                style: context.title.copyWith(fontSize: AppTextRole.titleSmall.fontSize, fontWeight: AppTextWeight.semibold.fontWeight, height: 1.2),
                softWrap: true,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 2),
              Text(
                scanData.brand,
                style: context.body.copyWith(color: scheme.textSecondary, fontSize: AppTextRole.bodySmall.fontSize, fontWeight: AppTextWeight.medium.fontWeight),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              Gap.h12,
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                    margin: EdgeInsets.only(top: 2.h),
                    width: 12.sp,
                    height: 12.sp,
                    decoration: BoxDecoration(color: scanData.impactColor, shape: BoxShape.circle),
                  ),
                  Gap.w12,
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        scanData.scoreAvailable
                            ? '${scanData.score}/100'
                            : 'Score unavailable',
                        style: context.title.copyWith(fontSize: AppTextRole.titleSmall.fontSize, fontWeight: AppTextWeight.bold.fontWeight, height: 1.0),
                      ),
                      Text(
                        scanData.scoreAvailable
                            ? band.label
                            : 'Not enough nutrition data',
                        style: context.body.copyWith(color: scheme.textMuted, fontSize: AppTextRole.bodySmall.fontSize, fontWeight: AppTextWeight.medium.fontWeight, height: 1.3),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildFactorSection(BuildContext context, {required String title, String? subtitle, required List<_HealthFactor> factors}) {
    if (factors.isEmpty) return const SizedBox.shrink();

    final scheme = context.appColorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              title,
              style: context.title.copyWith(fontSize: AppTextRole.titleSmall.fontSize, fontWeight: AppTextWeight.semibold.fontWeight),
            ),
            const Spacer(),
            if (subtitle != null) Text(subtitle, style: context.bodySm.copyWith(color: scheme.textMuted)),
          ],
        ),
        Gap.h12,
        ...factors.map((factor) => _FactorRow(factor: factor)),
      ],
    );
  }

  Widget _buildAnalyzedContent(BuildContext context) {
    final scheme = context.appColorScheme;
    final result = _analyzedResult!;

    return Container(
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: scheme.lavender,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: scheme.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(AppIcons.salad, color: scheme.info, size: 16.sp),
              Gap.w10,
              Expanded(
                child: Text('Health intelligence', softWrap: true, style: context.labelBold.copyWith(color: scheme.info)),
              ),
            ],
          ),
          Gap.h12,
          Text(
            result.impact,
            style: context.body.copyWith(fontWeight: AppTextWeight.semibold.fontWeight, fontSize: AppTextRole.bodySmall.fontSize, height: 1.4, color: scheme.textPrimary),
          ),
        ],
      ),
    );
  }

  Widget _buildActionButton(BuildContext context) {
    final notifier = context.watch<ScannerNotifier>();
    final isAnalyzed = _analyzedResult != null;

    if (isAnalyzed) {
      return GutButton(
        label: AppStrings.viewFullReportButton,
        onTap: () {
          final result = _analyzedResult!;
          Navigator.of(context).pop(result);
        },
      );
    }

    return GutButton(
      label: AppStrings.getPersonalizedInsightsLabel,
      isLoading: notifier.isAnalyzing,
      onTap: () async {
        final result = await notifier.analyzeBarcodeProduct(widget.product, capturedImage: widget.capturedImage, requestId: _analysisRequestId);
        if (!context.mounted) return;
        if (result != null) {
          Navigator.of(context).pop(result);
        } else {
          // Previously silent: the button just stopped spinning. Say why.
          final message = notifier.lastErrorWasOffline ? AppStrings.offlineMessage : AppStrings.failedToAnalyzeProduct;
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message), behavior: SnackBarBehavior.floating));
          }
        }
      },
    );
  }

  List<_HealthFactor> _getNegatives(BuildContext context) {
    final isAnalyzed = _analyzedResult != null;
    final items = <_HealthFactor>[];
    final n = widget.product.nutrients;
    final scheme = context.appColorScheme;
    final breakdown = widget.product.yukaBreakdown;
    final pts = breakdown.nutriScorePoints;

    // 1. Processing (NOVA 3/4)
    final nova = widget.product.novaGroup;
    if (nova != null && nova >= 3) {
      items.add(
        _HealthFactor(
          label: 'Processing',
          value: 'NOVA $nova',
          description: nova == 4 ? 'Ultra-processed food' : 'Processed food',
          color: nova == 4 ? scheme.error : scheme.warning,
          icon: AppIcons.package,
          isPositive: false,
        ),
      );
    }

    // 2. Saturated Fat (High)
    final pSatFat = pts['saturatedFat'] ?? 0;
    final valSatFat = n?.saturatedFat;
    if (pSatFat > 0 && valSatFat != null) {
      items.add(
        _HealthFactor(
          label: 'Saturated fat',
          value: '${valSatFat.toStringAsFixed(1)}g',
          description: pSatFat >= 5 ? 'High in saturated fat' : 'Significant saturated fat',
          color: pSatFat >= 5 ? scheme.error : scheme.warning,
          icon: AppIcons.droplet,
          isPositive: false,
          points: pSatFat,
        ),
      );
    }

    // 3. Sugar (High)
    final pSugar = pts['sugar'] ?? 0;
    final valSugar = n?.sugars;
    if (pSugar > 0 && valSugar != null) {
      items.add(
        _HealthFactor(
          label: 'Sugar',
          value: '${valSugar.toInt()}g',
          description: pSugar >= 5 ? 'Too much sugar' : 'High in sugar',
          color: pSugar >= 5 ? scheme.error : scheme.warning,
          icon: LucideIcons.box,
          isPositive: false,
          points: pSugar,
        ),
      );
    }

    // 4. Calories (High)
    final pEnergy = pts['energy'] ?? 0;
    final valCal = n?.calories;
    if (pEnergy > 0 && valCal != null) {
      items.add(
        _HealthFactor(
          label: 'Calories',
          value: '${valCal.toInt()} kcal',
          description: pEnergy >= 5 ? 'Very caloric' : 'High calorie density',
          color: pEnergy >= 5 ? scheme.error : scheme.warning,
          icon: AppIcons.flame,
          isPositive: false,
          points: pEnergy,
        ),
      );
    }

    // 5. Sodium (Salt)
    final pSodium = pts['sodium'] ?? 0;
    final valSalt = n?.salt;
    if (pSodium > 0 && valSalt != null) {
      items.add(
        _HealthFactor(
          label: 'Sodium',
          value: '${(valSalt * 400).toInt()}mg',
          description: pSodium >= 5 ? 'Too salty' : 'Significant sodium',
          color: pSodium >= 5 ? scheme.error : scheme.warning,
          icon: AppIcons.scale,
          isPositive: false,
          points: pSodium,
        ),
      );
    }

    // 6. Palm Oil (ingredient analysis)
    if (widget.product.ingredientAnalysisPalmOilFree == 'no') {
      items.add(_HealthFactor(label: 'Palm oil', value: 'Present', description: 'Contains palm oil', color: scheme.warning, icon: LucideIcons.treePalm, isPositive: false));
    }

    // 7. Environmental Footprint (Eco-Score D/E)
    final ecoNeg = widget.product.ecoscore?.toLowerCase();
    if (ecoNeg == 'd' || ecoNeg == 'e') {
      final ecoScore = widget.product.ecoscoreScore;
      items.add(
        _HealthFactor(
          label: 'Environment',
          value: 'Eco ${ecoNeg!.toUpperCase()}',
          description: ecoScore != null ? 'Low Eco-Score ($ecoScore/100)' : 'High environmental impact',
          color: ecoNeg == 'e' ? scheme.error : scheme.warning,
          icon: AppIcons.globe,
          isPositive: false,
        ),
      );
    }

    // 8. Allergens (caution — not a health penalty, but flag it loudly)
    final allergens = widget.product.allergens ?? const <String>[];
    final traces = widget.product.tracesTags ?? const <String>[];
    if (allergens.isNotEmpty || traces.isNotEmpty) {
      items.add(
        _HealthFactor(
          label: 'Allergens',
          value: allergens.isNotEmpty ? '${allergens.length}' : 'May contain',
          description: allergens.isNotEmpty ? 'Contains: ${allergens.take(3).join(', ')}${allergens.length > 3 ? ' +${allergens.length - 3} more' : ''}' : 'May contain: ${traces.take(2).join(', ')}',
          color: scheme.warning,
          icon: AppIcons.alertTriangle,
          details: [...allergens.map((a) => 'Contains: $a'), ...traces.map((t) => 'May contain: $t')],
          detailsArePlain: true,
          isPositive: false,
        ),
      );
    }

    // 9. Intelligence Warnings (if analyzed)
    if (isAnalyzed && _analyzedResult!.impactType == ImpactType.negative) {
      items.add(_HealthFactor(label: 'Caution', value: 'Alert', description: _analyzedResult!.impact, color: scheme.error, icon: AppIcons.alertTriangle, isPositive: false));
    }

    // 10. Additives: distinguish absent evidence from a complete empty list.
    final additiveStatus = widget.product.additiveDataStatus;
    final knownAdditives = (widget.product.additives ?? const <String>[])
        .where((additive) => additive.trim().isNotEmpty)
        .toList();
    final additiveCount =
        widget.product.additivesCount ?? knownAdditives.length;
    final riskyAdditives = widget.product.additiveConcerns
        .where(
          (additive) =>
              additive.level == AdditiveConcernLevel.higher ||
              additive.level == AdditiveConcernLevel.moderate,
        )
        .toList();

    if (additiveStatus == AdditiveDataStatus.unknown) {
      items.add(
        _HealthFactor(
          label: 'Additives',
          value: 'Unknown',
          description: widget.product.ingredientDataIncomplete
              ? 'Ingredient information is marked incomplete'
              : 'Ingredient information is not available',
          color: scheme.warning,
          icon: AppIcons.flaskConical,
          details: const [],
          isPositive: false,
        ),
      );
    } else if (widget.product.areAdditivesUnreliable) {
      final names = knownAdditives.take(3).join(', ');
      items.add(
        _HealthFactor(
          label: 'Additives',
          value: additiveCount > 0 ? '$additiveCount found' : 'Partial',
          description: names.isEmpty
              ? 'Ingredient data is incomplete; other additives may be unlisted'
              : 'Found $names; ingredient data is incomplete',
          color: scheme.warning,
          icon: AppIcons.flaskConical,
          details: knownAdditives,
          isPositive: false,
        ),
      );
    } else {
      if (riskyAdditives.isNotEmpty) {
        final names = riskyAdditives.map((a) => a.code.isNotEmpty ? a.code : a.name).join(', ');
        final hasHigher = riskyAdditives.any((a) => a.level == AdditiveConcernLevel.higher);
        items.add(
          _HealthFactor(
            label: 'Additives',
            value: widget.product.additivesCount?.toString() ?? riskyAdditives.length.toString(),
            description: '${hasHigher ? 'Avoid' : 'Limit'}: $names',
            color: hasHigher ? scheme.error : scheme.warning,
            icon: AppIcons.flaskConical,
            details: widget.product.additives ?? [],
            isPositive: false,
          ),
        );
      }
    }

    return items;
  }

  List<_HealthFactor> _getPositives(BuildContext context) {
    final isAnalyzed = _analyzedResult != null;
    final items = <_HealthFactor>[];
    final n = widget.product.nutrients;
    final scheme = context.appColorScheme;
    final breakdown = widget.product.yukaBreakdown;
    final pts = breakdown.nutriScorePoints;
    final additiveStatus = widget.product.additiveDataStatus;
    final knownAdditives = (widget.product.additives ?? const <String>[])
        .where((additive) => additive.trim().isNotEmpty)
        .toList();
    final additiveCount =
        widget.product.additivesCount ?? knownAdditives.length;
    final riskyAdditives = widget.product.additiveConcerns
        .where(
          (additive) =>
              additive.level == AdditiveConcernLevel.higher ||
              additive.level == AdditiveConcernLevel.moderate,
        )
        .toList();

    // 1. Personalized Insights (if analyzed)
    if (isAnalyzed && _analyzedResult!.impactType == ImpactType.positive) {
      items.add(_HealthFactor(label: 'For You', value: 'Personal', description: _analyzedResult!.impact, color: scheme.info, icon: AppIcons.userCheck, isPositive: true));
    }

    // 2. Calories (Low/Zero)
    final pEnergy = pts['energy'] ?? 10;
    final valCal = n?.calories;
    if (pEnergy <= 1 && valCal != null) {
      items.add(
        _HealthFactor(
          label: 'Calories',
          value: '${valCal.toInt()} kcal',
          description: valCal < 10 ? 'Zero calories' : 'Low calories',
          color: scheme.success,
          icon: AppIcons.flame,
          isPositive: true,
          points: pEnergy,
        ),
      );
    }

    // 3. Saturated Fat (Low/Zero)
    final pSatFat = pts['saturatedFat'] ?? 10;
    final valSatFat = n?.saturatedFat;
    if (pSatFat <= 1 && valSatFat != null) {
      items.add(
        _HealthFactor(
          label: 'Saturated fat',
          value: '${valSatFat.toStringAsFixed(1)}g',
          description: valSatFat == 0 ? 'No saturated fat' : 'Low saturated fat',
          color: scheme.success,
          icon: AppIcons.droplet,
          isPositive: true,
          points: pSatFat,
        ),
      );
    }

    // 4. Sugar (Low/Zero)
    final pSugar = pts['sugar'] ?? 10;
    final valSugar = n?.sugars;
    if (pSugar <= 1 && valSugar != null) {
      items.add(
        _HealthFactor(
          label: 'Sugar',
          value: '${valSugar.toInt()}g',
          description: valSugar == 0 ? 'No sugar' : 'Low sugar',
          color: scheme.success,
          icon: LucideIcons.box,
          isPositive: true,
          points: pSugar,
        ),
      );
    }

    // 5. Nutrients (Fiber, Protein)
    final pFiber = pts['fiber'] ?? 0;
    final valFib = n?.fiber;
    if (pFiber < 0 && valFib != null) {
      items.add(
        _HealthFactor(
          label: 'Fiber',
          value: '${valFib.toStringAsFixed(1)}g',
          description: pFiber <= -3 ? 'High fiber' : 'Source of fiber',
          color: scheme.success,
          icon: AppIcons.wheat,
          isPositive: true,
          points: pFiber,
        ),
      );
    }

    final pProt = pts['protein'] ?? 0;
    final valProt = n?.proteins;
    if (pProt < 0 && valProt != null) {
      items.add(
        _HealthFactor(
          label: 'Protein',
          value: '${valProt.toInt()}g',
          description: pProt <= -3 ? 'Excellent amount of protein' : 'Good source of protein',
          color: scheme.success,
          icon: AppIcons.dumbbell,
          isPositive: true,
          points: pProt,
        ),
      );
    }

    // 6. Salt (Low/Zero) — symmetry with the negatives side
    final pSodiumPos = pts['sodium'] ?? 10;
    final valSaltPos = n?.salt;
    if (pSodiumPos <= 1 && valSaltPos != null) {
      items.add(
        _HealthFactor(
          label: 'Salt',
          value: '${valSaltPos.toStringAsFixed(1)}g',
          description: valSaltPos < 0.1 ? 'Almost no salt' : 'Low in salt',
          color: scheme.success,
          icon: AppIcons.scale,
          isPositive: true,
          points: pSodiumPos,
        ),
      );
    }

    // 7. Fat (Low nutrient level)
    final levels = widget.product.nutrientLevels;
    final valFat = n?.fat;
    if (levels != null && levels.fat == 'low' && valFat != null) {
      items.add(_HealthFactor(label: 'Fat', value: '${valFat.toStringAsFixed(1)}g', description: 'Low in fat', color: scheme.success, icon: AppIcons.droplet, isPositive: true));
    }

    // 8. Diet-friendly verdicts (OFF ingredient analysis)
    if (widget.product.ingredientAnalysisVegan == 'yes') {
      items.add(
        _HealthFactor(label: 'Vegan', value: '', description: 'No animal-derived ingredients', color: scheme.success, icon: LucideIcons.sprout, isPositive: true, useTick: true, expandable: false),
      );
    }
    if (widget.product.ingredientAnalysisVegetarian == 'yes') {
      items.add(
        _HealthFactor(label: 'Vegetarian', value: '', description: 'No meat or fish ingredients', color: scheme.success, icon: AppIcons.leaf, isPositive: true, useTick: true, expandable: false),
      );
    }
    if (widget.product.ingredientAnalysisPalmOilFree == 'yes') {
      items.add(
        _HealthFactor(
          label: 'Palm oil free',
          value: '',
          description: 'No palm oil in the ingredient list',
          color: scheme.success,
          icon: LucideIcons.treePalm,
          isPositive: true,
          useTick: true,
          expandable: false,
        ),
      );
    }

    // 9. Environmental Footprint (Eco-Score A/B)
    final ecoPos = widget.product.ecoscore?.toLowerCase();
    if (ecoPos == 'a' || ecoPos == 'b') {
      final ecoScore = widget.product.ecoscoreScore;
      items.add(
        _HealthFactor(
          label: 'Environment',
          value: 'Eco ${ecoPos!.toUpperCase()}',
          description: ecoScore != null ? 'Great Eco-Score ($ecoScore/100)' : 'Low environmental impact',
          color: scheme.success,
          icon: AppIcons.globe,
          isPositive: true,
        ),
      );
    }

    // 10. Organic Bonus
    if (widget.product.isOrganic == true) {
      items.add(_HealthFactor(label: 'Organic', value: '', description: 'Certified organic product', color: scheme.success, icon: AppIcons.leaf, isPositive: true, useTick: true, expandable: false));
    }

    // 11. Processing (NOVA 1/2)
    final nova = widget.product.novaGroup;
    if (nova != null && nova <= 2) {
      items.add(
        _HealthFactor(
          label: 'Processing',
          value: 'NOVA $nova',
          description: nova == 1 ? 'Minimally processed' : 'Culinary ingredient',
          color: scheme.success,
          icon: AppIcons.utensils,
          isPositive: true,
        ),
      );
    }

    // 12. Additives (No Risky ones)
    if (additiveStatus != AdditiveDataStatus.unknown &&
        !widget.product.areAdditivesUnreliable &&
        riskyAdditives.isEmpty) {
      final noneDetected =
          additiveStatus == AdditiveDataStatus.noneDetected;
      items.add(
        _HealthFactor(
          label: 'Additives',
          value: noneDetected ? 'None detected' : additiveCount.toString(),
          description: noneDetected
              ? 'No additives detected in the available ingredient data'
              : 'No moderate or high concern additives detected',
          color: scheme.success,
          icon: noneDetected ? AppIcons.shieldCheck : AppIcons.flaskConical,
          details: knownAdditives,
          isPositive: true,
          useTick: noneDetected,
          expandable: !noneDetected,
        ),
      );
    }

    return items;
  }
}
