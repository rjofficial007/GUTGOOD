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

                // 3. Pattern context
                if (pattern != null) ...[PatternCard(pattern: pattern!, interactive: false, occurrenceContext: true), Gap.h10],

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

  /// Meal and symptom timeline, styled as separate connected cards.
  Widget _buildHeroCard(BuildContext context) {
    final style = pattern != null ? PatternCardStyle.forPattern(pattern!) : PatternCardStyle.forType('digestion');
    final accentColor = style.accentColor;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final mealParts = occurrence.mealName.split(',').map((part) => part.trim()).where((part) => part.isNotEmpty).toList();
    final mealTitle = mealParts.isNotEmpty ? mealParts.first : 'Meal logged';
    final mealDetails = mealParts.length > 1 ? mealParts.skip(1).join(', ') : null;
    final dateTimeText = [
      if ((occurrence.dateLabel ?? occurrence.date).trim().isNotEmpty) (occurrence.dateLabel ?? occurrence.date).trim(),
      if (occurrence.mealTime?.trim().isNotEmpty == true) occurrence.mealTime!.trim(),
    ].join(' · ');
    final symptom = occurrence.reaction.trim().isNotEmpty ? occurrence.reaction.trim() : 'Symptom logged';
    final delayText = _symptomDelayText(occurrence);
    final timingNotConfirmed = delayText?.toLowerCase().contains('not confirmed') ?? false;
    final severity = _severityValue(occurrence.symptomSeverity);
    final cardColor = isDark ? context.insightTheme.card : Colors.white;
    final primaryText = isDark ? context.insightTheme.textPrimary : const Color(0xFF171923);
    final secondaryText = isDark ? context.insightTheme.textSecondary : const Color(0xFF667085);

    return Column(
      children: [
        _buildMealCard(context, cardColor: cardColor, primaryText: primaryText, secondaryText: secondaryText, mealTitle: mealTitle, mealDetails: mealDetails, dateTimeText: dateTimeText),
        _buildTimelineConnector(
          accentColor: accentColor,
          headline: delayText ?? 'Symptom timing',
          subtitle: delayText == null
              ? 'Timing not recorded'
              : timingNotConfirmed
              ? 'No delay recorded for this meal'
              : 'Symptom observed after eating',
        ),
        _buildSymptomCard(cardColor: cardColor, primaryText: primaryText, secondaryText: secondaryText, accentColor: accentColor, style: style, symptom: symptom, severity: severity),
      ],
    );
  }

  Widget _buildMealCard(
    BuildContext context, {
    required Color cardColor,
    required Color primaryText,
    required Color secondaryText,
    required String mealTitle,
    required String? mealDetails,
    required String dateTimeText,
  }) {
    final accentColor = pattern != null ? PatternCardStyle.forPattern(pattern!).accentColor : PatternCardStyle.forType('digestion').accentColor;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final borderColor = isDark ? context.insightTheme.border : const Color(0xFFE7E8F4);

    return Container(
      padding: EdgeInsets.all(8.w),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(18.w),
        border: Border.all(color: borderColor),
        boxShadow: [if (!isDark) BoxShadow(color: const Color(0xFF201747).withValues(alpha: 0.04), blurRadius: 14.w, offset: Offset(0, 5.w))],
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(13.w),
            child: SizedBox(
              width: 116.w,
              height: 132.w,
              child: InsightUiKit.foodImage(
                mealTitle,
                imageUrl: occurrence.imageUrl,
                fit: BoxFit.cover,
                alignment: Alignment.center,
                placeholder: _mealImagePlaceholder(accentColor),
                errorWidget: _mealImagePlaceholder(accentColor),
              ),
            ),
          ),
          Gap.w12,
          Expanded(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 6.w, horizontal: 2.w),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _sectionPill(icon: LucideIcons.utensils, label: 'Meal', color: accentColor),
                  Gap.h8,
                  Text(
                    mealTitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.resolve(AppTextRole.callout, display: false, weight: AppTextWeight.bold, height: 1.2).copyWith(color: primaryText),
                  ),
                  if (mealDetails != null) ...[
                    Gap.h3,
                    Text(
                      mealDetails,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.resolve(AppTextRole.caption, display: false, weight: AppTextWeight.medium, height: 1.25).copyWith(color: secondaryText),
                    ),
                  ],
                  if (dateTimeText.isNotEmpty) ...[
                    Gap.h8,
                    Row(
                      children: [
                        Icon(LucideIcons.calendarDays, size: 15.w, color: secondaryText),
                        Gap.w5,
                        Expanded(
                          child: Text(
                            dateTimeText,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.resolve(AppTextRole.caption, display: false, weight: AppTextWeight.medium).copyWith(color: secondaryText),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _mealImagePlaceholder(Color accentColor) => ColoredBox(
    color: accentColor.withValues(alpha: 0.08),
    child: Center(
      child: Icon(LucideIcons.utensils, color: accentColor.withValues(alpha: 0.65), size: 28.w),
    ),
  );

  Widget _buildTimelineConnector({required Color accentColor, required String headline, required String subtitle}) => SizedBox(
    height: 76.w,
    child: Row(
      children: [
        SizedBox(
          width: 86.w,
          height: 76.w,
          child: Stack(
            children: [
              Positioned.fill(child: CustomPaint(painter: _TimelinePainter(color: accentColor))),
              Center(
                child: Container(
                  width: 34.w,
                  height: 34.w,
                  decoration: BoxDecoration(
                    color: accentColor.withValues(alpha: 0.10),
                    shape: BoxShape.circle,
                    border: Border.all(color: accentColor.withValues(alpha: 0.14)),
                  ),
                  alignment: Alignment.center,
                  child: Icon(LucideIcons.clock3, size: 17.w, color: accentColor),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.w),
            decoration: BoxDecoration(color: accentColor.withValues(alpha: 0.09), borderRadius: BorderRadius.circular(15.w)),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  headline,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.resolve(AppTextRole.caption, display: false, weight: AppTextWeight.bold).copyWith(color: accentColor),
                ),
                Gap.h2,
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.resolve(AppTextRole.caption2, display: false, weight: AppTextWeight.medium).copyWith(color: const Color(0xFF667085)),
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );

  Widget _buildSymptomCard({
    required Color cardColor,
    required Color primaryText,
    required Color secondaryText,
    required Color accentColor,
    required PatternCardStyle style,
    required String symptom,
    required int? severity,
  }) {
    final tint = accentColor.withValues(alpha: 0.055);
    final severityTint = accentColor.withValues(alpha: 0.06);
    final borderColor = accentColor.withValues(alpha: 0.18);

    return Container(
      padding: EdgeInsets.all(12.w),
      decoration: BoxDecoration(
        color: Color.alphaBlend(tint, cardColor),
        borderRadius: BorderRadius.circular(18.w),
        border: Border.all(color: borderColor),
        boxShadow: [BoxShadow(color: accentColor.withValues(alpha: 0.045), blurRadius: 14.w, offset: Offset(0, 5.w))],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 56.w,
            height: 56.w,
            decoration: BoxDecoration(color: accentColor.withValues(alpha: 0.12), shape: BoxShape.circle),
            alignment: Alignment.center,
            child: Icon(style.icon, size: 27.w, color: accentColor),
          ),
          Gap.w10,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                _sectionPill(icon: style.icon, label: 'Symptom', color: accentColor),
                Gap.h6,
                Text(
                  symptom,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.resolve(AppTextRole.callout, display: false, weight: AppTextWeight.bold).copyWith(color: primaryText),
                ),
              ],
            ),
          ),
          if (severity != null) ...[Gap.w8, _buildSeverityMeter(value: severity, accentColor: accentColor, background: severityTint, secondaryText: secondaryText)],
        ],
      ),
    );
  }

  Widget _sectionPill({required IconData icon, required String label, required Color color}) => Container(
    padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.w),
    decoration: BoxDecoration(color: color.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(100.w)),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13.w, color: color),
        Gap.w5,
        Text(
          label,
          style: AppTextStyles.resolve(AppTextRole.caption2, display: false, weight: AppTextWeight.semibold).copyWith(color: color),
        ),
      ],
    ),
  );

  Widget _buildSeverityMeter({required int value, required Color accentColor, required Color background, required Color secondaryText}) {
    final boundedValue = value.clamp(0, 5);
    return Container(
      width: 94.w,
      padding: EdgeInsets.symmetric(horizontal: 7.w, vertical: 9.w),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(14.w),
        border: Border.all(color: accentColor.withValues(alpha: 0.09)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Severity $value',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.resolve(AppTextRole.caption2, display: false, weight: AppTextWeight.bold).copyWith(color: accentColor),
          ),
          Gap.h5,
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: List.generate(
              5,
              (index) => Container(
                width: 9.w,
                height: 9.w,
                decoration: BoxDecoration(shape: BoxShape.circle, color: index < boundedValue ? accentColor : accentColor.withValues(alpha: 0.15)),
              ),
            ),
          ),
          Gap.h5,
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Mild', style: AppTextStyles.resolve(AppTextRole.caption2, display: false).copyWith(color: secondaryText)),
              Text('Severe', style: AppTextStyles.resolve(AppTextRole.caption2, display: false).copyWith(color: secondaryText)),
            ],
          ),
        ],
      ),
    );
  }

  String? _symptomDelayText(PatternOccurrence occurrence) {
    final minutes = occurrence.timeAfterMinutes;
    if (minutes != null && minutes >= 0) {
      if (minutes == 0) return 'At meal time';
      if (minutes < 60) return '$minutes minute${minutes == 1 ? '' : 's'} later';
      final hours = minutes ~/ 60;
      final remainingMinutes = minutes % 60;
      if (remainingMinutes == 0) {
        return '$hours hour${hours == 1 ? '' : 's'} later';
      }
      return '$hours hr $remainingMinutes min later';
    }

    final label = (occurrence.timeAfterLabel ?? occurrence.timeAfter).trim();
    return label.isEmpty ? null : label;
  }

  int? _severityValue(String? severity) {
    final value = severity?.trim();
    if (value == null || value.isEmpty) return null;
    final numericValue = int.tryParse(value);
    if (numericValue != null) return numericValue.clamp(0, 5);
    return switch (value.toLowerCase()) {
      'mild' => 1,
      'moderate' => 3,
      'severe' => 5,
      _ => null,
    };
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
                style: AppTextStyles.resolve(AppTextRole.caption, display: false, weight: AppTextWeight.semibold).copyWith(color: theme.textSecondary),
              ),
            ],
          ),
          Gap.h6,
          Text(
            '"${occurrence.notes}"',
            style: AppTextStyles.resolve(AppTextRole.caption, display: false, height: 1.3).copyWith(fontStyle: FontStyle.italic, color: theme.textPrimary),
          ),
        ],
      ),
    );
  }
}

class _TimelinePainter extends CustomPainter {
  const _TimelinePainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final centerX = size.width / 2;
    final arrowTipY = size.height - 4.w;
    final lineEndY = arrowTipY - 8.w;
    final linePaint = Paint()
      ..color = color.withValues(alpha: 0.65)
      ..strokeWidth = 1.5.w
      ..strokeCap = StrokeCap.round;

    for (var y = 0.0; y < lineEndY; y += 8.w) {
      final dashEndY = y + 3.w < lineEndY ? y + 3.w : lineEndY;
      canvas.drawLine(Offset(centerX, y), Offset(centerX, dashEndY), linePaint);
    }

    final arrow = Path()
      ..moveTo(centerX - 5.w, lineEndY)
      ..lineTo(centerX + 5.w, lineEndY)
      ..lineTo(centerX, arrowTipY)
      ..close();
    canvas.drawPath(arrow, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _TimelinePainter oldDelegate) => oldDelegate.color != color;
}
