import 'package:gutgood/core/constants/app_sizes.dart';
import 'package:gutgood/core/models/models.dart';
import 'package:gutgood/core/theme/app_palette.dart';
import 'package:gutgood/core/utils/responsive.dart';
import 'package:gutgood/core/widgets/dashboard_widgets.dart';
import 'package:gutgood/features/product_details/presentation/utils/scan_result_utils.dart';
import 'package:gutgood/features/product_details/presentation/widgets/scan_consumption_card.dart';
import 'package:gutgood/features/product_details/presentation/widgets/scan_result_widgets.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shimmer/shimmer.dart';

class ScanResultView extends StatelessWidget {
  const ScanResultView({super.key, required this.scanData, required this.cycleSyncEnabled, this.isLoading = false, this.onConsumptionResolved});

  final ScanResult scanData;
  final bool cycleSyncEnabled;
  final bool isLoading;
  final Future<bool> Function(bool consumed, DateTime? occurredAt)? onConsumptionResolved;

  @override
  Widget build(BuildContext context) {
    if (isLoading) return const _ScanResultLoadingSkeleton();

    final hasWorking = ScanWorkingSection.hasData(scanData);
    final hasWatch = ScanWatchSection.hasData(scanData);
    final cycleInsight = scanData.cycleInsight;
    final hasCycle = cycleSyncEnabled && (cycleInsight?.hasUsableContent ?? false);
    final foodSwap = scanData.effectiveFoodSwap;
    final hasSwaps = foodSwap?.alternatives.isNotEmpty == true;
    final hasAdditives = scanData.additiveConcerns.isNotEmpty;
    final hasIngredients = scanData.ingredients.isNotEmpty;
    final hasAllergens = scanData.allergens != null && parseAllergenItems(scanData.allergens).isNotEmpty;

    final needsConsumption = onConsumptionResolved != null && scanData.needsConsumptionConfirmation && scanData.consumed == null;

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: AppSizes.p16, vertical: AppSizes.p16),
      child: Column(
        children: [
          // 1. Food identity header (photo + brand + name + summary)
          DashboardEntrance(delay: 50, child: ScanScoreHeader(scanData: scanData)),
          Gap.h20,

          // 2. Score gauge + band + "Why this score" expandable breakdown
          if (scanData.scoreAvailable) ...[DashboardEntrance(delay: 100, child: ScanScoreSection(scanData: scanData)), Gap.h20],

          // 3. Quick-signal metric cards (Gut Impact, NOVA, Gut Barrier, Processing)
          DashboardEntrance(delay: 150, child: ScanMetricsRow(scanData: scanData)),
          Gap.h20,

          // 4. "Did you eat this?" prompt card (below metrics row, above detailed insights; hides once answered)
          if (needsConsumption) ...[
            DashboardEntrance(
              delay: 170,
              child: ScanConsumptionCard(scanData: scanData, onConsumptionResolved: onConsumptionResolved!),
            ),
            Gap.h20,
          ],

          // 5. Personalized cycle context belongs near the core scan assessment
          if (hasCycle) ...[DashboardEntrance(delay: 190, child: CycleInsightSection(insight: cycleInsight!)), Gap.h20],

          // 5. What works for you (Positives)
          if (hasWorking) ...[DashboardEntrance(delay: 200, child: ScanWorkingSection(scanData: scanData)), Gap.h20],

          // 6. What to watch (Negatives + tappable additives/allergens)
          if (hasWatch) ...[DashboardEntrance(delay: 250, child: ScanWatchSection(scanData: scanData)), Gap.h20],

          // 7. Better Swaps (tappable cards + working "+ Add")
          if (hasSwaps) ...[DashboardEntrance(delay: 340, child: ScanSwapsSection(foodSwap: foodSwap!)), Gap.h20],

          // 8. Additives (tappable rows → additive detail)
          if (hasAdditives) ...[DashboardEntrance(delay: 360, child: ScanAdditivesSection(scanData: scanData)), Gap.h20],

          // 9. Ingredients section (modern cards → ingredient list)
          if (hasIngredients) ...[DashboardEntrance(delay: 380, child: ScanIngredientsSection(scanData: scanData)), Gap.h20],

          // 10. Allergens section (modern cards → allergen list)
          if (hasAllergens) ...[DashboardEntrance(delay: 400, child: ScanAllergensSection(scanData: scanData)), Gap.h20],

          // 11. Scan details (provenance footer)
          DashboardEntrance(delay: 420, child: ScanDetailsCard(scanData: scanData)),
          Gap.h20,

          // 12. Footer nudge into chat
          const DashboardEntrance(delay: 440, child: ScanFooterCard()),
        ],
      ),
    );
  }
}

class _ScanResultLoadingSkeleton extends StatelessWidget {
  const _ScanResultLoadingSkeleton();

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 16.w),
    child: Shimmer.fromColors(
      baseColor: AppPalette.shimmerBase(context),
      highlightColor: AppPalette.shimmerHighlight(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _block(width: 104.w, height: 104.w, radius: 20.w),
              Gap.w14,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _block(width: 112.w, height: 12.w),
                    Gap.h8,
                    _block(height: 22.w),
                    Gap.h12,
                    _block(width: 132.w, height: 12.w),
                    Gap.h8,
                    _block(width: 88.w, height: 12.w),
                  ],
                ),
              ),
            ],
          ),
          Gap.h20,
          _card(
            height: 144.w,
            child: Row(
              children: [
                _block(width: 104.w, height: 104.w, radius: 52.w),
                Gap.w16,
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _block(width: 138.w, height: 16.w),
                      Gap.h10,
                      _block(height: 12.w),
                      Gap.h8,
                      _block(width: 150.w, height: 12.w),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Gap.h16,
          Row(
            children: List.generate(
              4,
              (index) => Expanded(
                child: Padding(
                  padding: EdgeInsets.only(right: index == 3 ? 0 : 8.w),
                  child: _card(
                    height: 84.w,
                    padding: EdgeInsets.all(10.w),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _block(width: 38.w, height: 38.w, radius: 19.w),
                        Gap.h8,
                        _block(width: 42.w, height: 10.w),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          Gap.h20,
          _card(
            height: 210.w,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _block(width: 160.w, height: 16.w),
                Gap.h18,
                ...List.generate(
                  3,
                  (_) => Padding(
                    padding: EdgeInsets.only(bottom: 12.w),
                    child: Row(
                      children: [
                        _block(width: 34.w, height: 34.w, radius: 17.w),
                        Gap.w12,
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _block(width: 142.w, height: 12.w),
                              Gap.h6,
                              _block(height: 10.w),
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
          Gap.h20,
          _card(
            height: 160.w,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _block(width: 104.w, height: 16.w),
                Gap.h14,
                Row(
                  children: List.generate(
                    4,
                    (index) => Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(right: index == 3 ? 0 : 10.w),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _block(height: 58.w, radius: 12.w),
                            Gap.h8,
                            _block(width: 48.w, height: 10.w),
                            Gap.h6,
                            _block(width: 40.w, height: 9.w),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Gap.h20,
          _card(
            height: 82.w,
            child: Row(
              children: [
                _block(width: 42.w, height: 42.w, radius: 21.w),
                Gap.w12,
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _block(width: 100.w, height: 14.w),
                      Gap.h8,
                      _block(height: 11.w),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Gap.h24,
        ],
      ),
    ),
  );

  Widget _card({required double height, required Widget child, EdgeInsets? padding}) => Container(
    width: double.infinity,
    height: height,
    padding: padding ?? EdgeInsets.all(16.w),
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20.w)),
    child: child,
  );

  Widget _block({required double height, double? width, double? radius}) => Container(
    width: width,
    height: height,
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(radius ?? 7.w)),
  );
}
