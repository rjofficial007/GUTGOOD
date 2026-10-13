import 'package:flutter/material.dart';
import 'package:gutgood/core/constants/app_sizes.dart';
import 'package:gutgood/core/models/models.dart';
import 'package:gutgood/core/theme/app_text_styles.dart';
import 'package:gutgood/core/theme/insight_theme.dart';
import 'package:gutgood/core/utils/responsive.dart';
import 'package:gutgood/core/widgets/gut_app_bar.dart';
import 'package:gutgood/features/insights/presentation/widgets/insight_feed/insight_ui_kit.dart';
import 'package:gutgood/features/insights/presentation/widgets/pattern_grid.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Meal & Symptom Breakdown — Synergy-style UI/UX presentation.
class MealSymptomDetailScreen extends StatelessWidget {
  const MealSymptomDetailScreen({super.key, required this.occurrence, this.pattern, this.swap});

  final PatternOccurrence occurrence;
  final BodyPattern? pattern;
  final FoodSwap? swap;

  @override
  Widget build(BuildContext context) {
    final theme = context.insightTheme;

    return Scaffold(
      backgroundColor: theme.scaffold,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          // Standard GutSliverAppBar
          GutSliverAppBar(title: 'Meal & symptom', centerTitle: true, showBrandingIcon: false, backgroundColor: theme.scaffold),

          // --- Body Content --------------------------------------------------
          SliverPadding(
            padding: EdgeInsets.fromLTRB(16.w, 4.w, 16.w, 24.w),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                // 1. HERO MEAL CARD
                _buildHeroCard(context),
                Gap.h10,

                // 3. WHY THIS HAPPENS (PATTERN EXPLANATION)
                if (pattern != null) ...[_buildPatternExplanationCard(context), Gap.h10],

                // 4. YOUR NOTE CARD
                if (occurrence.notes != null && occurrence.notes!.isNotEmpty) ...[_buildNoteCard(context), Gap.h10],

                Gap.h6,
              ]),
            ),
          ),
        ],
      ),
    );
  }

  /// 1. Top Hero Meal Card (Solid Black card layout with dynamic food blending & domain accent)
  Widget _buildHeroCard(BuildContext context) {
    final style = pattern != null ? PatternCardStyle.forPattern(pattern!) : PatternCardStyle.forType('digestion');
    final imageUrl = occurrence.imageUrl;
    final accentColor = style.accentColor;
    const cardBgColor = Color(0xFF0F1015);

    final dateStr = occurrence.dateLabel ?? occurrence.date;
    final timeStr = occurrence.mealTime ?? 'Logged meal';
    final subtitle = '$dateStr • $timeStr';

    final reactionText = occurrence.reaction.isNotEmpty ? occurrence.reaction : 'Observation logged';
    final timeAfterStr = occurrence.timeAfterLabel ?? occurrence.timeAfter;
    final metaText = timeAfterStr.isNotEmpty ? '$reactionText • Observed $timeAfterStr after eating' : reactionText;

    final rawTypeLabel = style.label;
    final severityLabel = occurrence.symptomSeverity;

    return Container(
      height:
          160.w *
          (MediaQuery.textScalerOf(context).scale(16) / 16)
              .clamp(1.0, double.infinity)
              .toDouble(),
      decoration: BoxDecoration(color: cardBgColor, borderRadius: BorderRadius.circular(24.w)),
      clipBehavior: Clip.antiAlias,
      child: Row(
        children: [
          // 1. Left Content Section
          Expanded(
            child: Padding(
              padding: EdgeInsets.fromLTRB(16.w, 14.w, 12.w, 14.w),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // Top Texts
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Domain Category Tag Pill
                      Container(
                        padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.w),
                        decoration: BoxDecoration(
                          color: accentColor.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(100.w),
                          border: Border.all(color: accentColor.withValues(alpha: 0.40), width: 0.8.w),
                        ),
                        child: Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 4.w,
                          children: [
                            Icon(style.icon, size: 12.w, color: accentColor),
                            Text(
                              rawTypeLabel,
                              style: AppTextStyles.resolve(
                                    AppTextRole.caption2,
                                    display: false,
                                    weight: AppTextWeight.semibold,
                                    height: 1.2,
                                  )
                                  .copyWith(
                                    color: accentColor,
                                  ),
                            ),
                          ],
                        ),
                      ),
                      Gap.h6,

                      // Line 1: Bold Title
                      Text(
                        occurrence.mealName,
                        softWrap: true,
                        style: AppTextStyles.resolve(
                              AppTextRole.callout,
                              display: false,
                              weight: AppTextWeight.semibold,
                              height: 1.3,
                            )
                            .copyWith(
                              color: Colors.white,
                            ),
                      ),
                      Gap.h2,

                      // Line 2: Subtitle
                      Text(
                        subtitle,
                        softWrap: true,
                        style: AppTextStyles.resolve(
                              AppTextRole.caption,
                              display: false,
                              weight: AppTextWeight.semibold,
                              height: 1.3,
                            )
                            .copyWith(
                              color: accentColor,
                            ),
                      ),
                      Gap.h4,

                      // Line 3: Meta bullet points
                      Text(
                        metaText,
                        softWrap: true,
                        style: AppTextStyles.resolve(
                              AppTextRole.caption2,
                              display: false,
                              weight: AppTextWeight.regular,
                              height: 1.35,
                            )
                            .copyWith(
                              color: const Color(0xFF94A3B8),
                            ),
                      ),
                    ],
                  ),

                  // Bottom Badge Tag Row
                  if (severityLabel != null && severityLabel.isNotEmpty)
                    Container(
                      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.w),
                      decoration: BoxDecoration(
                        color: accentColor.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(100.w),
                        border: Border.all(color: accentColor.withValues(alpha: 0.40), width: 0.8.w),
                      ),
                      child: Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 5.w,
                        children: [
                          Container(
                            width: 5.w,
                            height: 5.w,
                            decoration: BoxDecoration(color: accentColor, shape: BoxShape.circle),
                          ),
                          Text(
                            '${severityLabel[0].toUpperCase()}${severityLabel.substring(1).toLowerCase()} severity',
                            style: AppTextStyles.resolve(
                                  AppTextRole.caption2,
                                  display: false,
                                  weight: AppTextWeight.semibold,
                                )
                                .copyWith(
                                  color: accentColor,
                                ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),

          // 2. Right Side Image (Blended with black background)
          SizedBox(
            width: 130.w,
            height: double.infinity,
            child: Stack(
              children: [
                Positioned.fill(
                  child: ShaderMask(
                    shaderCallback: (rect) => const LinearGradient(
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                      colors: [Colors.transparent, Colors.white24, Colors.white],
                      stops: [0.0, 0.28, 0.65],
                    ).createShader(rect),
                    blendMode: BlendMode.dstIn,
                    child: InsightUiKit.foodImage(
                      occurrence.mealName,
                      imageUrl: imageUrl,
                      fit: BoxFit.cover,
                      alignment: Alignment.center,
                      placeholder: Container(
                        color: Colors.white.withValues(alpha: 0.05),
                        child: Center(
                          child: Icon(style.icon, color: accentColor.withValues(alpha: 0.5), size: 28.w),
                        ),
                      ),
                      errorWidget: Container(
                        color: Colors.white.withValues(alpha: 0.05),
                        child: Center(
                          child: Icon(style.icon, color: accentColor.withValues(alpha: 0.7), size: 28.w),
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                        colors: [cardBgColor, cardBgColor.withValues(alpha: 0.2), cardBgColor.withValues(alpha: 0.0)],
                        stops: const [0.0, 0.35, 1.0],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// 3. Pattern Observation Card
  Widget _buildPatternExplanationCard(BuildContext context) {
    final theme = context.insightTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final explanationText = pattern!.description.isNotEmpty ? pattern!.description : 'Your logs show this association, but they do not establish why it happened.';

    return Container(
      padding: EdgeInsets.all(12.w),
      decoration: BoxDecoration(
        color: isDark ? theme.card : Colors.white,
        borderRadius: BorderRadius.circular(18.w),
        border: Border.all(color: isDark ? theme.border : const Color(0xFFE2E8F0), width: 1.w),
        boxShadow: [BoxShadow(color: isDark ? Colors.black.withValues(alpha: 0.15) : const Color(0xFF17171B).withValues(alpha: 0.03), blurRadius: 6.w, offset: Offset(0, 2.w))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 28.w,
                height: 28.w,
                decoration: BoxDecoration(color: isDark ? const Color(0xFF7C3AED).withValues(alpha: 0.20) : const Color(0xFFEDE9FE), shape: BoxShape.circle),
                alignment: Alignment.center,
                child: Icon(LucideIcons.lightbulb, size: 14.w, color: isDark ? const Color(0xFFA78BFA) : const Color(0xFF7C3AED)),
              ),
              Gap.w8,
              Text(
                'Pattern Observation',
                style: AppTextStyles.resolve(
                      AppTextRole.compactLabel,
                      display: false,
                      weight: AppTextWeight.bold,
                    )
                    .copyWith(
                      color: theme.textPrimary,
                    ),
              ),
            ],
          ),
          Gap.h8,
          Text(
            explanationText,
            style: AppTextStyles.resolve(
                  AppTextRole.caption,
                  display: false,
                  weight: AppTextWeight.medium,
                  height: 1.35,
                )
                .copyWith(
                  color: theme.textSecondary,
                ),
          ),
        ],
      ),
    );
  }

  /// 4. Your Note Card
  Widget _buildNoteCard(BuildContext context) {
    final theme = context.insightTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      padding: EdgeInsets.all(12.w),
      decoration: BoxDecoration(
        color: isDark ? theme.card : Colors.white,
        borderRadius: BorderRadius.circular(18.w),
        border: Border.all(color: isDark ? theme.border : const Color(0xFFE2E8F0), width: 1.w),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 24.w,
                height: 24.w,
                decoration: BoxDecoration(color: isDark ? theme.cardSubtle : const Color(0xFFF1F5F9), shape: BoxShape.circle),
                alignment: Alignment.center,
                child: Icon(LucideIcons.stickyNote, size: 12.w, color: theme.textSecondary),
              ),
              Gap.w6,
              Text(
                'Your Note',
                style: AppTextStyles.resolve(
                      AppTextRole.caption,
                      display: false,
                      weight: AppTextWeight.semibold,
                    )
                    .copyWith(
                      color: theme.textSecondary,
                    ),
              ),
            ],
          ),
          Gap.h6,
          Text(
            '"${occurrence.notes}"',
            style: AppTextStyles.resolve(
                  AppTextRole.caption,
                  display: false,
                  height: 1.3,
                )
                .copyWith(
                  fontStyle: FontStyle.italic,
                  color: theme.textPrimary,
                ),
          ),
        ],
      ),
    );
  }
}
