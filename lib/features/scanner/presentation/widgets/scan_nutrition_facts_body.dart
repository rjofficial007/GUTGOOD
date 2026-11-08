part of 'scan_detail_sections.dart';

/// Scan nutrition facts body.

class _NutritionFactsBody extends StatefulWidget {
  const _NutritionFactsBody({required this.product});

  final OffProduct product;

  @override
  State<_NutritionFactsBody> createState() => _NutritionFactsBodyState();
}

class _NutritionFactsBodyState extends State<_NutritionFactsBody> {
  bool _perServing = false;

  @override
  Widget build(BuildContext context) {
    final scheme = context.appColorScheme;
    final product = widget.product;
    final levels = product.nutrientLevels;
    final base = product.nutrients;
    final serving = product.servingNutrients;
    final active = (_perServing && serving != null) ? serving : base;
    final perLabel = _per100Label(product);
    final knownLevels = <MapEntry<String, String>>[
      MapEntry('Fat', levels?.fat ?? 'unknown'),
      MapEntry('Sat. fat', levels?.saturatedFat ?? 'unknown'),
      MapEntry('Sugars', levels?.sugars ?? 'unknown'),
      MapEntry('Salt', levels?.salt ?? 'unknown'),
    ].where((entry) => entry.value != 'unknown').toList();
    final hasNutrition = active != null &&
        [
          active.calories,
          active.fat,
          active.saturatedFat,
          active.carbs,
          active.sugars,
          active.fiber,
          active.proteins,
          active.salt,
        ].any((value) => value != null);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Traffic-light levels
        if (knownLevels.isNotEmpty) ...[
          Wrap(
            spacing: AppSizes.p8,
            runSpacing: AppSizes.p8,
            children: knownLevels
                .map((entry) => _levelChip(context, entry.key, entry.value))
                .toList(),
          ),
          Gap.h12,
        ],

        // Per 100 g ↔ per serving toggle (only when OFF provides serving data)
        if (serving != null) ...[
          _ServingToggle(
            per100g: 'Per $perLabel',
            perServing: 'Per serving${(product.servingSize ?? '').isNotEmpty ? ' (${product.servingSize})' : ''}',
            perServingActive: _perServing,
            onChanged: (v) => setState(() => _perServing = v),
          ),
          Gap.h12,
        ],

        if (active != null && hasNutrition) ...[
          if (active.calories != null)
            _nutrientRow(context, 'Energy', _fmtKcal(active.calories), emphasis: true),
          if (active.fat != null) _nutrientRow(context, 'Fat', _fmtGrams(active.fat)),
          if (active.saturatedFat != null)
            _nutrientRow(context, 'of which saturated fat', _fmtGrams(active.saturatedFat), indent: true),
          if (active.carbs != null)
            _nutrientRow(context, 'Carbohydrates', _fmtGrams(active.carbs)),
          if (active.sugars != null)
            _nutrientRow(context, 'of which sugars', _fmtGrams(active.sugars), indent: true),
          if (active.fiber != null) _nutrientRow(context, 'Fiber', _fmtGrams(active.fiber)),
          if (active.proteins != null)
            _nutrientRow(context, 'Proteins', _fmtGrams(active.proteins)),
          if (active.salt != null)
            _nutrientRow(context, 'Salt', _fmtGrams(active.salt), last: true),
          Gap.h8,
          Text(
            _perServing && serving != null ? 'Per serving of ${product.servingSize ?? 'one portion'}.' : 'Per $perLabel, as declared on the pack.',
            style: context.bodySm.copyWith(color: scheme.textMuted),
          ),
        ],
      ],
    );
  }

  Widget _levelChip(BuildContext context, String label, String level) {
    final scheme = context.appColorScheme;
    final (color, bg) = switch (level) {
      'low' => (scheme.success, scheme.softSuccess),
      'moderate' => (scheme.warning, scheme.softWarning),
      'high' => (scheme.error, scheme.softError),
      _ => (scheme.textMuted, scheme.surfaceSubtle),
    };
    return Container(
      padding: EdgeInsets.symmetric(horizontal: AppSizes.p10, vertical: AppSizes.p6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppSizes.r100),
        border: Border.all(color: color.withAlpha(120)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8.0.w,
            height: 8.0.w,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          Gap.w6,
          Text(label, style: context.bodySm.copyWith(color: scheme.textPrimary)),
          Gap.w4,
          Text(level == 'unknown' ? '—' : level.toLowerCase(), style: context.labelBold.copyWith(color: color, fontSize: AppTextRole.caption.fontSize)),
        ],
      ),
    );
  }

  Widget _nutrientRow(BuildContext context, String label, String value, {bool emphasis = false, bool indent = false, bool last = false}) {
    final scheme = context.appColorScheme;
    return Container(
      padding: EdgeInsets.symmetric(vertical: 8.0.h),
      decoration: BoxDecoration(
        border: last ? null : Border(bottom: BorderSide(color: scheme.borderSubtle)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: emphasis
                  ? context.bodyBold.copyWith(fontWeight: AppTextWeight.bold.fontWeight)
                  : indent
                  ? context.bodySm.copyWith(color: scheme.textSecondary)
                  : context.bodyBold.copyWith(color: scheme.textPrimary, fontWeight: AppTextWeight.semibold.fontWeight),
            ),
          ),
          Text(value, style: emphasis ? context.bodyBold : context.bodySm.copyWith(color: scheme.textSecondary)),
        ],
      ),
    );
  }
}

String _per100Label(OffProduct product) => product.nutrientDataPer == '100ml'
    ? '100 ml'
    : product.nutrientDataPer == 'serving'
    ? 'serving'
    : '100 g';

String _fmtGrams(num? value) {
  if (value == null) return '—';
  if (value == value.roundToDouble()) return '${value.toInt()} g';
  return '${value.toStringAsFixed(1)} g';
}

String _fmtKcal(num? value) => value == null ? '—' : '${value.round()} kcal';

// -----------------------------------------------------------------------------
// Ingredients
// -----------------------------------------------------------------------------

