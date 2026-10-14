import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:gutgood/core/constants/app_icons.dart';
import 'package:gutgood/core/constants/app_sizes.dart';
import 'package:gutgood/core/constants/app_strings.dart';
import 'package:gutgood/core/data/additive_concern_db.dart';
import 'package:gutgood/core/models/models.dart';
import 'package:gutgood/core/router/app_routes.dart';
import 'package:gutgood/core/theme/app_color_scheme.dart';
import 'package:gutgood/core/theme/app_text_styles.dart';
import 'package:gutgood/core/theme/app_visual_style.dart';
import 'package:gutgood/core/theme/insight_bento_theme.dart';
import 'package:gutgood/core/utils/responsive.dart';
import 'package:gutgood/core/widgets/dashboard_widgets.dart';
import 'package:gutgood/core/widgets/gut_app_bar.dart';
import 'package:gutgood/features/product_details/presentation/pages/additive_level_colors.dart';
import 'package:gutgood/features/product_details/presentation/utils/scan_result_utils.dart';

/// Additive detail screen redesigned to match brand style: header, 2x2 grid,
/// tip, and related list, all within responsive containers.
class AdditiveDetailScreen extends StatelessWidget {
  const AdditiveDetailScreen({super.key, required this.concern});

  final AdditiveConcern concern;

  static BentoTone toneFor(AdditiveConcernLevel level) => switch (level) {
    AdditiveConcernLevel.higher => BentoTone.coral,
    AdditiveConcernLevel.moderate => BentoTone.amber,
    AdditiveConcernLevel.low => BentoTone.mint,
    AdditiveConcernLevel.unknown => BentoTone.white,
  };

  static String _take(AdditiveConcern c) => c.whyFlagged.isNotEmpty ? c.whyFlagged : AppStrings.noConcernsTypicalAmounts;

  static String _carefulFor(AdditiveConcern c) {
    if (c.carefulFor.isNotEmpty) return c.carefulFor;
    return switch (c.level) {
      AdditiveConcernLevel.higher => AppStrings.carefulHighFallback,
      AdditiveConcernLevel.moderate => AppStrings.carefulModerateFallback,
      AdditiveConcernLevel.low => AppStrings.carefulLowFallback,
      AdditiveConcernLevel.unknown => AppStrings.carefulUnknownFallback,
    };
  }

  static String _tip(AdditiveConcern c) {
    if (c.tip.isNotEmpty) return c.tip;
    return switch (c.level) {
      AdditiveConcernLevel.higher => AppStrings.tipHighFallback,
      AdditiveConcernLevel.moderate => AppStrings.tipModerateFallback,
      AdditiveConcernLevel.low => AppStrings.tipLowFallback,
      AdditiveConcernLevel.unknown => AppStrings.tipUnknownFallback,
    };
  }

  static String _impactBody(AdditiveConcernLevel level) => switch (level) {
    AdditiveConcernLevel.higher => AppStrings.impactHighBody,
    AdditiveConcernLevel.moderate => AppStrings.impactModerateBody,
    AdditiveConcernLevel.low => AppStrings.impactLowBody,
    AdditiveConcernLevel.unknown => AppStrings.impactUnknownBody,
  };

  @override
  Widget build(BuildContext context) {
    final scheme = context.appColorScheme;
    final related = AdditiveConcernDb.relatedTo(concern);
    final relatedAll = AdditiveConcernDb.relatedTo(concern, limit: 100);
    final description = '${concern.whatItIs} ${concern.whyUsed}';
    final tone = toneFor(concern.level);
    final palette = context.bentoTheme.bento(tone);

    return Scaffold(
      backgroundColor: scheme.cardBackground,
      body: SafeArea(
        top: false,
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            const GutSliverAppBar(),
            SliverToBoxAdapter(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final horizontalPadding = constraints.maxWidth < 400 ? AppSizes.p12 : AppSizes.p16;

                  return Padding(
                    padding: EdgeInsets.fromLTRB(horizontalPadding, AppSizes.p8, horizontalPadding, AppSizes.p20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        DashboardEntrance(delay: 40, child: _buildMainCard(context, palette, description, constraints.maxWidth)),
                        Gap.h12,
                        DashboardEntrance(delay: 240, child: _buildTipCard(context, constraints.maxWidth)),
                        if (related.isNotEmpty) ...[Gap.h24, DashboardEntrance(delay: 300, child: _buildRelatedSection(context, related, relatedAll, constraints.maxWidth))],
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMainCard(BuildContext context, BentoPalette palette, String description, double width) {
    final scheme = context.appColorScheme;
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(BentoMetrics.padding.w),
      decoration: BoxDecoration(gradient: palette.gradient, borderRadius: BorderRadius.circular(BentoMetrics.heroRadius.w)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Row
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              _iconCircle(icon: AdditiveLevelColors.iconFor(concern.level), iconColor: palette.tagForeground, background: palette.tagBackground, size: 38.w),
              Gap.w12,
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        concern.name,
                        softWrap: true,
                        style: AppTextStyles.resolve(
                              AppTextRole.callout,
                              display: false,
                              weight: AppTextWeight.semibold,
                              height: 1.3,
                            )
                            .copyWith(
                              color: scheme.textPrimary,
                            ),
                      ),
                      Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          _BentoRiskPill(label: concern.riskLabel, palette: palette),
                          if (concern.category.isNotEmpty)
                            Text(
                              concern.category,
                              softWrap: true,
                              style: AppTextStyles.resolve(
                                    AppTextRole.caption,
                                    display: false,
                                    weight: AppTextWeight.medium,
                                  )
                                  .copyWith(
                                    color: scheme.textSecondary,
                                  ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          // Description
          Text(
            description,
            style: AppTextStyles.resolve(
                  width < 380 ? AppTextRole.footnote : AppTextRole.footnoteComfortable,
                  display: false,
                  weight: AppTextWeight.regular,
                  height: 1.35,
                )
                .copyWith(
                  color: scheme.textPrimary.withValues(alpha: 0.8),
                ),
          ),
          Gap.h10,
          // Grid
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: Column(
                    children: [
                      Expanded(
                        child: _insightCard(context, title: AppStrings.whyItsUsed, text: concern.whyUsed, icon: AppIcons.leaf, tone: BentoTone.mint),
                      ),
                      Gap.h8,
                      Expanded(
                        child: _insightCard(context, title: AppStrings.whoToBeCareful, text: _carefulFor(concern), icon: AppIcons.user, tone: BentoTone.coral),
                      ),
                    ],
                  ),
                ),
                Gap.w8,
                Expanded(
                  child: Column(
                    children: [
                      Expanded(
                        child: _insightCard(context, title: AppStrings.gutGoodTake, text: _take(concern), icon: AppIcons.alertCircle, tone: BentoTone.amber),
                      ),
                      Gap.h8,
                      Expanded(child: _scoreCard(context)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _insightCard(BuildContext context, {required String title, required String text, required IconData icon, required BentoTone tone}) {
    final scheme = context.appColorScheme;
    final palette = context.bentoTheme.bento(tone);
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(BentoMetrics.padding.w),
      decoration: BoxDecoration(gradient: palette.gradient, borderRadius: BorderRadius.circular(BentoMetrics.radius.w)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: palette.tagForeground, size: 18.w),
          Gap.h10,
          Text(
            title,
            style: AppTextStyles.resolve(
                  AppTextRole.compactLabel,
                  display: false,
                  weight: AppTextWeight.bold,
                  height: 1.1,
                  letterSpacing: 0,
                )
                .copyWith(
                  color: scheme.textPrimary,
                ),
          ),
          Gap.h6,
          Text(
            text,
            style: AppTextStyles.resolve(
                  AppTextRole.caption,
                  display: false,
                  weight: AppTextWeight.regular,
                  height: 1.3,
                )
                .copyWith(
                  color: scheme.textSecondary,
                ),
            softWrap: true,
          ),
        ],
      ),
    );
  }

  Widget _scoreCard(BuildContext context) {
    final scheme = context.appColorScheme;
    final palette = context.bentoTheme.bento(BentoTone.white);
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(BentoMetrics.padding.w),
      decoration: BoxDecoration(gradient: palette.gradient, borderRadius: BorderRadius.circular(BentoMetrics.radius.w)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(AppIcons.barChart, color: palette.tagForeground, size: 18.w),
              const Spacer(),
              _BentoRiskPill(label: AppStrings.scorePointsShort(concern.scoreImpactPts), palette: context.bentoTheme.bento(toneFor(concern.level))),
            ],
          ),
          Gap.h10,
          Text(
            AppStrings.impactOnYourScore,
            style: AppTextStyles.resolve(
                  AppTextRole.compactLabel,
                  display: false,
                  weight: AppTextWeight.bold,
                  height: 1.1,
                  letterSpacing: 0,
                )
                .copyWith(
                  color: scheme.textPrimary,
                ),
          ),
          Gap.h6,
          Text(
            _impactBody(concern.level),
            style: AppTextStyles.resolve(
                  AppTextRole.caption,
                  display: false,
                  height: 1.3,
                )
                .copyWith(
                  color: scheme.textSecondary,
                ),
          ),
        ],
      ),
    );
  }

  Widget _buildTipCard(BuildContext context, double width) {
    final t = context.bentoTheme;
    return InkWell(
      onTap: () => context.push(AppRoutes.chat),
      borderRadius: BorderRadius.circular(BentoMetrics.radius.w),
      child: Container(
        padding: EdgeInsets.all(BentoMetrics.padding.w),
        decoration: BoxDecoration(
          color: t.mint.withAlpha(16),
          borderRadius: BorderRadius.circular(BentoMetrics.radius.w),
          // border: Border.all(color: t.mint.withAlpha(40)),
        ),
        child: Row(
          children: [
            Container(
              padding: EdgeInsets.all(8.w),
              decoration: BoxDecoration(color: t.mint.withAlpha(26), shape: BoxShape.circle),
              child: Icon(AppIcons.lightbulb, size: 18.w, color: t.mint),
            ),
            Gap.w12,
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    AppStrings.tipTitle,
                    style: AppTextStyles.resolve(
                          AppTextRole.subheadline,
                          display: false,
                          weight: AppTextWeight.semibold,
                        )
                        .copyWith(
                          color: t.mint,
                        ),
                  ),
                  Gap.h2,
                  Text(
                    _tip(concern),
                    style: AppTextStyles.resolve(
                          AppTextRole.caption,
                          display: false,
                          weight: AppTextWeight.regular,
                        )
                        .copyWith(
                          color: t.textTertiary,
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

  Widget _buildRelatedSection(BuildContext context, List<AdditiveConcern> related, List<AdditiveConcern> relatedAll, double width) {
    final isCupertino = AppVisualStyle.useCupertinoLook;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 4.w),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Text(
                  AppStrings.relatedAdditives,
                  softWrap: true,
                  style: AppTextStyles.resolve(
                        AppTextRole.footnote,
                        display: false,
                        weight: AppTextWeight.semibold,
                        height: 1.3,
                      )
                      .copyWith(
                        color: context.bentoTheme.textTertiary,
                      ),
                ),
              ),
              if (relatedAll.length > related.length)
                Semantics(
                  button: true,
                  label: AppStrings.seeAll,
                  onTap: () => context.push(
                    AppRoutes.additivesList,
                    extra: AdditiveListArgs(items: relatedAll, title: AppStrings.relatedAdditives),
                  ),
                  excludeSemantics: true,
                  child: InkWell(
                    onTap: () => context.push(
                      AppRoutes.additivesList,
                      extra: AdditiveListArgs(items: relatedAll, title: AppStrings.relatedAdditives),
                    ),
                    child: SizedBox(
                      height: isCupertino ? 44 : null,
                      child: Center(
                        heightFactor: isCupertino ? null : 1,
                        child: Row(
                          children: [
                            Text(
                              AppStrings.seeAll,
                              style: AppTextStyles.resolve(
                                    AppTextRole.footnote,
                                    display: false,
                                    weight: AppTextWeight.semibold,
                                  )
                                  .copyWith(
                                    color: context.bentoTheme.positive,
                                  ),
                            ),
                            Gap.w2,
                            Icon(Icons.chevron_right_rounded, color: context.bentoTheme.positive, size: 18.w),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        Gap.h12,
        Column(children: List.generate(related.length, (index) => _relatedAdditiveRow(context, related[index], width: width))),
      ],
    );
  }

  Widget _relatedAdditiveRow(BuildContext context, AdditiveConcern additive, {required double width}) {
    final t = context.bentoTheme;
    final isCupertino = AppVisualStyle.useCupertinoLook;
    final levelColors = AdditiveLevelColors.of(context, additive.level);
    final dotColor = additiveConcernColor(context, additive.level);

    return Container(
      margin: EdgeInsets.only(bottom: 8.h),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => context.push(AppRoutes.additiveDetail, extra: additive),
          borderRadius: BorderRadius.circular(12),
          child: Container(
            constraints: BoxConstraints(minHeight: isCupertino ? 44 : 0),
            padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
            decoration: BoxDecoration(color: levelColors.background, borderRadius: BorderRadius.circular(12)),
            child: Row(
              children: [
                Container(
                  padding: EdgeInsets.all(8.w),
                  decoration: BoxDecoration(color: levelColors.iconBackground, shape: BoxShape.circle),
                  child: Icon(AdditiveLevelColors.iconFor(additive.level), size: 18.sp, color: levelColors.accent),
                ),
                Gap.w12,
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        additive.displayTitle,
                        softWrap: true,
                        style: AppTextStyles.resolve(
                              AppTextRole.subheadline,
                              display: false,
                              weight: AppTextWeight.semibold,
                            )
                            .copyWith(
                              color: t.textPrimary,
                            ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        additive.whyFlagged.isNotEmpty ? additive.whyFlagged : additive.whatItIs,
                        style: AppTextStyles.resolve(
                              AppTextRole.caption,
                              display: false,
                              weight: AppTextWeight.regular,
                            )
                            .copyWith(
                              color: t.textSecondary,
                            ),
                        softWrap: true,
                      ),
                    ],
                  ),
                ),
                Gap.w8,
                Container(
                  width: 8.sp,
                  height: 8.sp,
                  decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
                ),
                Gap.w8,
                Icon(AppIcons.chevronRight, size: 16.sp, color: levelColors.accent.withAlpha(150)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _iconCircle({required IconData icon, required Color iconColor, required Color background, required double size}) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(color: background, shape: BoxShape.circle),
    alignment: Alignment.center,
    child: Icon(icon, color: iconColor, size: size * 0.52),
  );
}

class _BentoRiskPill extends StatelessWidget {
  const _BentoRiskPill({required this.label, required this.palette});
  final String label;
  final BentoPalette palette;

  @override
  Widget build(BuildContext context) => Wrap(
    crossAxisAlignment: WrapCrossAlignment.center,
    spacing: 4,
    children: [
      Container(
        width: 6,
        height: 6,
        decoration: BoxDecoration(color: palette.tagForeground, shape: BoxShape.circle),
      ),
      Text(
        label,
        softWrap: true,
        style: AppTextStyles.resolve(
              AppTextRole.caption2,
              display: false,
              weight: AppTextWeight.semibold,
            )
            .copyWith(
              color: palette.tagForeground,
            ),
      ),
    ],
  );
}
