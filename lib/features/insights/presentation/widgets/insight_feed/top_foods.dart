part of 'insights_feed.dart';

/// Top food and impact chart presentation components.

class _TopFoodsSection extends StatelessWidget {
  const _TopFoodsSection({required this.insight});

  final AIInsight insight;

  @override
  Widget build(BuildContext context) {
    final foodItems = <TopFoodItemData>[];
    final seen = <String>{};

    int countOccurrences(String foodName) {
      final key = foodName.toLowerCase().trim();
      if (key.isEmpty) return 0;
      var n = 0;
      for (final impact in insight.foodImpacts) {
        if (impact.food.toLowerCase().trim() == key) n++;
      }
      return n;
    }

    if (insight.healingSummary?.foods.isNotEmpty == true) {
      for (final f in insight.healingSummary!.foods) {
        final key = f.name.toLowerCase().trim();
        if (key.isEmpty || !seen.add(key)) continue;
        final n = countOccurrences(f.name);
        final countStr = n > 0 ? '${n}x logged' : '';
        final desc = f.effect?.trim().isNotEmpty == true ? f.effect : null;
        foodItems.add(TopFoodItemData(title: f.name, frequency: countStr, badge: 'Supportive', imageUrl: f.imageUrl, description: desc, isPositive: true));
      }
    }

    for (final f in insight.healingFoods) {
      final key = f.name.toLowerCase().trim();
      if (key.isEmpty || !seen.add(key)) continue;
      final n = countOccurrences(f.name);
      final countStr = n > 0 ? '${n}x logged' : '';
      final desc = f.effect.trim().isNotEmpty ? f.effect : null;
      foodItems.add(TopFoodItemData(title: f.name, frequency: countStr, badge: 'Supportive', imageUrl: f.userImageUrl?.trim().isNotEmpty == true ? f.userImageUrl : f.imageUrl, description: desc, isPositive: true));
    }

    for (final f in insight.foodImpacts.where((i) {
      final type = i.impactType.toLowerCase();
      return type == 'positive' || type == 'healing' || type == 'good' || type == 'supportive';
    })) {
      final key = f.food.toLowerCase().trim();
      if (key.isEmpty || !seen.add(key)) continue;
      final n = countOccurrences(f.food);
      final countStr = n > 0 ? '${n}x logged' : f.dateLabel;
      final desc = f.effect.trim().isNotEmpty ? f.effect : null;
      foodItems.add(TopFoodItemData(title: f.food, frequency: countStr, badge: 'Positive', imageUrl: f.userImageUrl?.trim().isNotEmpty == true ? f.userImageUrl : f.imageUrl, description: desc, isPositive: true));
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isCupertino = AppVisualStyle.useCupertinoLook;

    if (foodItems.isEmpty) {
      return Container(
        width: double.infinity,
        padding: EdgeInsets.all(12.w),
        decoration: BoxDecoration(
          color: context.insightTheme.card,
          borderRadius: BorderRadius.circular(18.w),
          border: Border.all(color: context.insightColor(const Color(0xFFE2E8F0))),
        ),
        child: FoodImpactSectionHeader(
          title: 'Discover Your Top Foods',
          subtitle: 'Log a few meals and we’ll start finding what works for you.',
          icon: LucideIcons.leaf,
          iconColor: const Color(0xFF15803D),
          trailing: Semantics(
            button: true,
            label: 'Log Meal',
            onTap: () => openScannerAndProcessResult(context, 'meal'),
            excludeSemantics: true,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => openScannerAndProcessResult(context, 'meal'),
              child: SizedBox(
                height: isCupertino ? 44 : null,
                child: Center(
                  heightFactor: isCupertino ? null : 1,
                  child: Container(
                    padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 6.w),
                    decoration: BoxDecoration(color: const Color(0xFF15803D), borderRadius: BorderRadius.circular(12.w)),
                    child: Text(
                      'Log Meal',
                      style: AppTextStyles.resolve(
                            AppTextRole.caption2,
                            display: false,
                            weight: AppTextWeight.semibold,
                          )
                          .copyWith(
                            color: Colors.white,
                          ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(12.w),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF102319) : const Color(0xFFF6FBF7),
        borderRadius: BorderRadius.circular(18.w),
        border: Border.all(color: isDark ? const Color(0xFF22C55E).withValues(alpha: 0.28) : const Color(0xFFD8F0E2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FoodImpactSectionHeader(
            title: 'Your Top Foods',
            subtitle: 'Based on your logs, these foods are linked to positive impact for you.',
            icon: LucideIcons.leaf,
            iconColor: const Color(0xFF15803D),
            trailing: FoodImpactSectionAction(
              label: 'View All',
              onPressed: () => context.push(AppRoutes.topFoods, extra: insight),
            ),
          ),
          Gap.h12,
          SizedBox(
            height: 150.w * math.max(1.0, MediaQuery.textScalerOf(context).scale(12) / 12),
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: foodItems.length,
              separatorBuilder: (_, _) => SizedBox(width: 7.w),
              itemBuilder: (context, index) => _WeeklyTopFoodCard(
                item: foodItems[index],
                onTap: () => context.push(AppRoutes.topFoods, extra: insight),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _WeeklyTopFoodCard extends StatelessWidget {
  const _WeeklyTopFoodCard({required this.item, required this.onTap});

  final TopFoodItemData item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final green = isDark ? const Color(0xFF4ADE80) : const Color(0xFF087443);
    final lightGreen = isDark ? const Color(0xFF14532D).withValues(alpha: 0.55) : const Color(0xFFE1F7E9);
    final description = item.description?.trim().isNotEmpty == true ? item.description! : 'Positive response in your logs';

    return SizedBox(
      width: 120.w,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: context.insightTheme.card,
          borderRadius: BorderRadius.circular(14.w),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.14 : 0.06),
              blurRadius: 10.w,
              offset: Offset(0, 3.w),
            ),
          ],
        ),
        child: Material(
          color: context.insightTheme.card,
          borderRadius: BorderRadius.circular(14.w),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DynamicFoodImage(
                  keyword: item.title,
                  imageUrl: item.imageUrl,
                  width: double.infinity,
                  height: 80.w,
                  fit: BoxFit.cover,
                  placeholder: Container(color: lightGreen),
                  errorWidget: Container(
                    color: lightGreen,
                    alignment: Alignment.center,
                    child: Icon(LucideIcons.leaf, color: green, size: 20.w),
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(6.w, 5.w, 6.w, 6.w),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.title,
                          softWrap: true,
                          style: AppTextStyles.resolve(
                                AppTextRole.caption,
                                display: false,
                                weight: AppTextWeight.semibold,
                              )
                              .copyWith(
                                color: context.insightColor(const Color(0xFF0F172A)),
                              ),
                        ),
                        Gap.h2,
                        Text(
                          description,
                          softWrap: true,
                          style: AppTextStyles.resolve(
                                AppTextRole.caption2,
                                display: false,
                              )
                              .copyWith(
                                color: context.insightColor(const Color(0xFF64748B)),
                              ),
                        ),
                        const Spacer(),
                        Container(
                            padding: EdgeInsets.symmetric(horizontal: 5.w, vertical: 2.w),
                            decoration: BoxDecoration(color: lightGreen, borderRadius: BorderRadius.circular(8.w)),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 12.w,
                                  height: 12.w,
                                  decoration: BoxDecoration(color: green, shape: BoxShape.circle),
                                  child: Icon(Icons.arrow_upward_rounded, size: 9.w, color: Colors.white),
                                ),
                                Gap.w3,
                                Text(
                                  'Positive',
                                  style: AppTextStyles.resolve(
                                        AppTextRole.caption2,
                                        display: false,
                                        weight: AppTextWeight.semibold,
                                      )
                                      .copyWith(
                                        color: green,
                                      ),
                                ),
                              ],
                            ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
