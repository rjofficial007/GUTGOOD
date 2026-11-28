part of 'scan_result_widgets.dart';

/// Ingredient presentation component.

class ScanIngredientsSection extends StatelessWidget {
  const ScanIngredientsSection({super.key, required this.scanData});
  final ScanResult scanData;

  @override
  Widget build(BuildContext context) {
    final t = context.bentoTheme;
    final ingredients = scanData.ingredients;
    final visible = ingredients.take(3).toList();
    final hasItems = ingredients.isNotEmpty;
    final hasMore = ingredients.length > visible.length;

    if (!hasItems) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(AppIcons.leaf, color: t.positive, size: 20.sp),
            Gap.w10,
            Expanded(
              child: _ScanHeaderWithSeeAll(
                title: AppStrings.ingredientsTitle,
                subtitle: 'Tap an ingredient to see details',
                showAction: hasMore,
                onTap: () => context.push(
                  AppRoutes.scanListDetail,
                  extra: ScanListDetailArgs(kind: ScanListKind.ingredients, scan: scanData),
                ),
              ),
            ),
          ],
        ),
        Gap.h16,
        ...visible.map((ing) {
          final isPos = ingredientImpactTone(ing.impact) == IngredientImpactTone.positive;
          final color = ingredientImpactColor(context, ing.impact);
          return _buildModernFactorCard(
            context,
            _ScanFactor(
              trailing: const SizedBox(),
              icon: AppIcons.leaf,
              iconColor: color,
              title: ing.name,
              subtitle: ing.impact.isNotEmpty ? ing.impact : (isPos ? 'Beneficial gut food component' : 'Potential trigger ingredient'),
              badgeColor: color,
              onTap: () => context.push(
                AppRoutes.scanListDetail,
                extra: ScanListDetailArgs(kind: ScanListKind.ingredients, scan: scanData),
              ),
            ),
            isPositive: isPos,
          );
        }),
      ],
    );
  }
}

/// 🌟 Section 9b: Allergens section (modern cards → allergen list detail).
