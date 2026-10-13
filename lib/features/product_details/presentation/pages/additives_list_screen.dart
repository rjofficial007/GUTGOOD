import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:gutgood/core/constants/app_icons.dart';
import 'package:gutgood/core/constants/app_sizes.dart';
import 'package:gutgood/core/constants/app_strings.dart';
import 'package:gutgood/core/data/additive_concern_db.dart';
import 'package:gutgood/core/models/navigation/route_arguments.dart';
import 'package:gutgood/core/router/app_routes.dart';
import 'package:gutgood/core/theme/app_color_scheme.dart';
import 'package:gutgood/core/theme/app_text_styles.dart';
import 'package:gutgood/core/theme/insight_bento_theme.dart';
import 'package:gutgood/core/utils/responsive.dart';
import 'package:gutgood/core/widgets/dashboard_widgets.dart';
import 'package:gutgood/core/widgets/gut_app_bar.dart';
import 'package:gutgood/features/product_details/presentation/pages/additive_level_colors.dart';

/// Full additives list screen redesigned for compactness and brand style.
class AdditivesListScreen extends StatelessWidget {
  const AdditivesListScreen({super.key, required this.args});

  final AdditiveListArgs args;

  static int _rank(AdditiveConcernLevel level) => switch (level) {
    AdditiveConcernLevel.higher => 3,
    AdditiveConcernLevel.moderate => 2,
    AdditiveConcernLevel.low => 1,
    AdditiveConcernLevel.unknown => 0,
  };

  static BentoTone toneFor(AdditiveConcernLevel level) => switch (level) {
    AdditiveConcernLevel.higher => BentoTone.coral,
    AdditiveConcernLevel.moderate => BentoTone.amber,
    AdditiveConcernLevel.low => BentoTone.mint,
    AdditiveConcernLevel.unknown => BentoTone.white,
  };

  @override
  Widget build(BuildContext context) {
    final scheme = context.appColorScheme;
    final sorted = [...args.items]..sort((a, b) => _rank(b.level).compareTo(_rank(a.level)));
    return Scaffold(
      backgroundColor: scheme.cardBackground,
      body: SafeArea(
        top: false,
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            const GutSliverAppBar(),
            SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.fromLTRB(16.w, 12.w, 16.w, 32.w),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _ListHeader(title: args.title, subtitle: args.subtitle, count: sorted.length),
                    Gap.h16,
                    if (sorted.isEmpty)
                      Padding(
                        padding: EdgeInsets.symmetric(vertical: 40.w),
                        child: Center(
                          child: Text(
                            AppStrings.noAdditivesFound,
                            style: AppTextStyles.resolve(
                                  AppTextRole.footnote,
                                  display: false,
                                  weight: AppTextWeight.regular,
                                )
                                .copyWith(
                                  color: scheme.textSecondary,
                                ),
                          ),
                        ),
                      )
                    else
                      for (var i = 0; i < sorted.length; i++)
                        Padding(
                          padding: EdgeInsets.only(bottom: BentoMetrics.gridGap.w),
                          child: DashboardEntrance(
                            delay: 60 + i * 40,
                            child: _AdditiveCard(concern: sorted[i]),
                          ),
                        ),
                    Gap.h12,
                    const DashboardEntrance(delay: 320, child: _WhyItMattersCard()),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ListHeader extends StatelessWidget {
  const _ListHeader({required this.title, required this.subtitle, required this.count});

  final String title;
  final String subtitle;
  final int count;

  @override
  Widget build(BuildContext context) {
    final scheme = context.appColorScheme;
    final palette = context.bentoTheme.bento(BentoTone.white);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: AppTextStyles.resolve(
                      AppTextRole.title2,
                      display: true,
                      weight: AppTextWeight.bold,
                      height: 1.1,
                      letterSpacing: 0,
                    )
                    .copyWith(
                      color: scheme.textPrimary,
                    ),
              ),
              if (subtitle.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  subtitle,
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
            ],
          ),
        ),
        const SizedBox(width: 12),
        Container(
          width: 82.w,
          padding: EdgeInsets.symmetric(vertical: 10.w),
          decoration: BoxDecoration(gradient: palette.gradient, borderRadius: BorderRadius.circular(BentoMetrics.radiusSm.w)),
          child: Column(
            children: [
              Text(
                '$count',
                style: AppTextStyles.resolve(
                      AppTextRole.title2,
                      display: true,
                      weight: AppTextWeight.bold,
                      letterSpacing: 0,
                    )
                    .copyWith(
                      color: scheme.textPrimary,
                    ),
              ),
              Text(
                'TOTAL\nADDITIVES',
                textAlign: TextAlign.center,
                style: AppTextStyles.resolve(
                      AppTextRole.caption2,
                      display: false,
                      weight: AppTextWeight.bold,
                      height: 1.1,
                      letterSpacing: 0,
                    )
                    .copyWith(
                      color: scheme.textSecondary,
                    ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _AdditiveCard extends StatelessWidget {
  const _AdditiveCard({required this.concern});

  final AdditiveConcern concern;

  @override
  Widget build(BuildContext context) {
    final scheme = context.appColorScheme;
    final tone = AdditivesListScreen.toneFor(concern.level);
    final palette = context.bentoTheme.bento(tone);
    final title = concern.code.isEmpty ? concern.name : '${concern.name} (${concern.code})';
    final description = concern.whyFlagged.isNotEmpty ? '${concern.whyUsed} ${concern.whyFlagged}.' : concern.whyUsed;

    return InkWell(
      borderRadius: BorderRadius.circular(BentoMetrics.radius.w),
      onTap: () => context.push(AppRoutes.additiveDetail, extra: concern),
      child: Container(
        padding: EdgeInsets.all(BentoMetrics.padding.w),
        decoration: BoxDecoration(gradient: palette.gradient, borderRadius: BorderRadius.circular(BentoMetrics.radius.w)),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 38.w,
              height: 38.w,
              decoration: BoxDecoration(color: palette.tagBackground, shape: BoxShape.circle),
              child: Icon(AdditiveLevelColors.iconFor(concern.level), size: 22.w, color: palette.tagForeground),
            ),
            Gap.w12,
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    softWrap: true,
                    style: AppTextStyles.resolve(
                          AppTextRole.subheadline,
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
                      _ListRiskBadge(label: concern.concernLabel, color: palette.tagForeground, background: palette.tagBackground),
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
                  Gap.h6,
                  Text(
                    description,
                    softWrap: true,
                    style: AppTextStyles.resolve(
                          AppTextRole.footnote,
                          display: false,
                          weight: AppTextWeight.regular,
                          height: 1.4,
                        )
                        .copyWith(
                          color: scheme.textSecondary,
                        ),
                  ),
                ],
              ),
            ),
            Gap.w6,
            Padding(
              padding: EdgeInsets.only(top: 2.w),
              child: Icon(AppIcons.chevronRight, size: 20.w, color: palette.tagForeground),
            ),
          ],
        ),
      ),
    );
  }
}

class _ListRiskBadge extends StatelessWidget {
  const _ListRiskBadge({required this.label, required this.color, required this.background});
  final String label;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) => Wrap(
    crossAxisAlignment: WrapCrossAlignment.center,
    spacing: 4,
    children: [
      Container(
        width: 6,
        height: 6,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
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
              color: color,
            ),
      ),
    ],
  );
}

class _WhyItMattersCard extends StatelessWidget {
  const _WhyItMattersCard();

  @override
  Widget build(BuildContext context) {
    final scheme = context.appColorScheme;
    final palette = context.bentoTheme.bento(BentoTone.mint);
    return Container(
      padding: EdgeInsets.all(BentoMetrics.padding.w),
      decoration: BoxDecoration(gradient: palette.gradient, borderRadius: BorderRadius.circular(BentoMetrics.radius.w)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 44.w,
            height: 44.w,
            decoration: BoxDecoration(color: palette.tagBackground, shape: BoxShape.circle),
            child: Icon(AppIcons.brain, size: 22.w, color: palette.tagForeground),
          ),
          Gap.h12,
          Text(
            AppStrings.whyDoesThisMatter,
            style: AppTextStyles.resolve(
                  AppTextRole.callout,
                  display: false,
                  weight: AppTextWeight.bold,
                  letterSpacing: 0,
                )
                .copyWith(
                  color: scheme.textPrimary,
                ),
          ),
          Gap.h6,
          Text(
            AppStrings.whyAdditivesMatterBody,
            style: AppTextStyles.resolve(
                  AppTextRole.footnote,
                  display: false,
                  weight: AppTextWeight.regular,
                  height: 1.35,
                )
                .copyWith(
                  color: scheme.textSecondary,
                ),
          ),
        ],
      ),
    );
  }
}
