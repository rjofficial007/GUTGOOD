part of 'scan_result_widgets.dart';

/// Better-swap presentation components.

class ScanSwapsSection extends StatelessWidget {
  const ScanSwapsSection({super.key, required this.foodSwap});
  final FoodSwap foodSwap;

  @override
  Widget build(BuildContext context) {
    final t = context.bentoTheme;
    final alternatives = foodSwap.alternatives;
    if (alternatives.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: t.orange.withAlpha(26), shape: BoxShape.circle),
              child: Icon(AppIcons.lightbulb, size: 22.sp, color: t.orange),
            ),
            Gap.w12,
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    AppStrings.betterSwapsLabel,
                    style: AppTextStyles.resolve(
                          AppTextRole.subheadline,
                          display: false,
                          weight: AppTextWeight.semibold,
                        )
                        .copyWith(
                          color: t.textPrimary,
                        ),
                  ),
                  Text(
                    'Options based on the available food data.',
                    style: AppTextStyles.resolve(
                          AppTextRole.footnote,
                          display: false,
                          weight: AppTextWeight.regular,
                        )
                        .copyWith(
                          color: t.textSecondary,
                        ),
                  ),
                ],
              ),
            ),
          ],
        ),
        Gap.h16,
        SizedBox(
          height:
              230.h *
              (MediaQuery.textScalerOf(context).scale(16) / 16)
                  .clamp(1.0, double.infinity)
                  .toDouble(),
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: alternatives.length,
            separatorBuilder: (_, _) => Gap.w10,
            itemBuilder: (context, i) {
              final alternative = alternatives[i];
              final swap = ProductSwap.fromMap(alternative.toMap());
              return InkWell(
                onTap: () => context.push(AppRoutes.swapDetail, extra: swap),
                borderRadius: BorderRadius.circular(AppSizes.r20),
                child: SwapCard(
                  title: alternative.name,
                  subtitle: alternative.reason ?? alternative.whyBetterOption ?? '',
                  imageKeyword: alternative.imageKeyword?.isNotEmpty == true ? alternative.imageKeyword! : alternative.name,
                  imageUrl: swap.imageUrl,
                  tag: (alternative.tag ?? alternative.impactLevel).capitalizeFirst(),
                  cardHeight: 230,
                  width: 200,
                  imageHeight: 120,
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

/// 🌟 Section 8: Additives (modern cards → additive detail; clean state when none).
