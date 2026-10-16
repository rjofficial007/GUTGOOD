import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:gutgood/core/constants/app_sizes.dart';
import 'package:gutgood/core/router/app_routes.dart';
import 'package:gutgood/core/theme/app_color_scheme.dart';
import 'package:gutgood/core/theme/app_text_styles.dart';
import 'package:gutgood/core/utils/responsive.dart';
import 'package:gutgood/features/insights/presentation/providers/insights_notifier.dart';
import 'package:gutgood/features/scanner/presentation/utils/scanner_route_handler.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// The exact GenZ-styled Insights Empty State Card View for [InsightsScreen].
class InsightsGenzEmptyState extends StatelessWidget {
  const InsightsGenzEmptyState({
    super.key,
    required this.recentMeals,
    required this.recentSymptoms,
    this.isLoading = false,
  });

  final int recentMeals;
  final int recentSymptoms;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final scheme = context.appColorScheme;

    final mealTarget = InsightsNotifier.initialMealLogTarget; // 3
    final symptomTarget = InsightsNotifier.initialSymptomLogTarget; // 1

    final mealsDone = recentMeals >= mealTarget;
    final symptomsDone = recentSymptoms >= symptomTarget;
    final completedCount = (mealsDone ? 1 : 0) + (symptomsDone ? 1 : 0);

    final mealCountClamped = recentMeals.clamp(0, mealTarget);
    final symptomCountClamped = recentSymptoms.clamp(0, symptomTarget);

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(16.w, 6.w, 16.w, 32.w),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. Header Eyebrow
          Text(
            'YOUR FOOD · YOUR SYMPTOMS',
            style: AppTextStyles.resolve(
              AppTextRole.caption,
              weight: AppTextWeight.bold,
              letterSpacing: 1.2,
            ).copyWith(color: scheme.textMuted),
          ),
          Gap.h6,

          // 2. Rotated Title Sticker ("let's build your baseline")
          RichText(
            text: TextSpan(
              style: TextStyle(
                fontFamily: 'SF Pro Rounded',
                fontSize: 32.sp,
                fontWeight: FontWeight.w900,
                letterSpacing: -1.4,
                height: 1.05,
                color: scheme.textPrimary,
              ),
              children: [
                const TextSpan(text: "let's build your\n"),
                WidgetSpan(
                  alignment: PlaceholderAlignment.middle,
                  child: Transform.rotate(
                    angle: -0.026,
                    child: Container(
                      padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 2.w),
                      decoration: BoxDecoration(
                        color: const Color(0xFFC9FF3B), // GenZ Lime
                        borderRadius: BorderRadius.circular(10.w),
                      ),
                      child: Text(
                        'baseline',
                        style: TextStyle(
                          color: const Color(0xFF0B0B12),
                          fontFamily: 'SF Pro Rounded',
                          fontSize: 32.sp,
                          fontWeight: FontWeight.w900,
                          height: 1.0,
                          letterSpacing: -1.4,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Gap.h16,

          // 3. Main Hero Card (GenZ Lilac Tile)
          Container(
            padding: EdgeInsets.fromLTRB(20.w, 24.w, 20.w, 24.w),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1E182A) : const Color(0xFFB9A2FF), // GenZ Lilac
              borderRadius: BorderRadius.circular(28.w),
              border: Border.all(
                color: isDark ? const Color(0xFF322749) : const Color(0xFFA58BFC),
              ),
              boxShadow: [
                if (!isDark)
                  BoxShadow(
                    color: const Color(0xFFB9A2FF).withValues(alpha: 0.35),
                    blurRadius: 18.w,
                    offset: Offset(0, 8.w),
                  ),
              ],
            ),
            child: Column(
              children: [
                // Asset Art (Bulb)
                Image.asset(
                  'assets/images/a-bulb.webp',
                  package: 'genz_insights',
                  width: 140.w,
                  height: 140.w,
                  fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) => Container(
                    width: 110.w,
                    height: 110.w,
                    decoration: const BoxDecoration(
                      color: Color(0xFFC9FF3B),
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: Icon(Icons.auto_awesome_rounded, size: 48.w, color: const Color(0xFF0B0B12)),
                  ),
                ),
                Gap.h12,

                // Card Title
                Text(
                  'unlock your insights',
                  style: TextStyle(
                    fontSize: 32.sp,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -1.2,
                    height: 1.0,
                    color: isDark ? Colors.white : const Color(0xFF0B0B12),
                    fontFamily: 'SF Pro Rounded',
                  ),
                  textAlign: TextAlign.center,
                ),
                Gap.h10,

                // Card Description
                SizedBox(
                  width: 280.w,
                  child: Text(
                    'log 3 meals and 1 symptom to unlock your gut score and tailored health patterns.',
                    style: TextStyle(
                      color: isDark ? Colors.white70 : const Color(0xFF0B0B12).withValues(alpha: 0.72),
                      fontSize: 14.sp,
                      fontWeight: FontWeight.w600,
                      height: 1.35,
                      fontFamily: 'SF Pro Rounded',
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
                Gap.h20,

                // Primary CTA: Scan a Meal
                GestureDetector(
                  onTap: () => openScannerAndProcessResult(context, 'food'),
                  child: Container(
                    height: 52.w,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: isDark ? Colors.white : const Color(0xFF0B0B12),
                      borderRadius: BorderRadius.circular(100.w),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          'scan a meal',
                          style: TextStyle(
                            color: isDark ? const Color(0xFF0B0B12) : Colors.white,
                            fontSize: 15.sp,
                            fontWeight: FontWeight.w900,
                            fontFamily: 'SF Pro Rounded',
                          ),
                        ),
                        Gap.w8,
                        Icon(
                          LucideIcons.arrowRight,
                          color: isDark ? const Color(0xFF0B0B12) : Colors.white,
                          size: 18.w,
                        ),
                      ],
                    ),
                  ),
                ),
                Gap.h10,

                // Secondary CTA: Log a Symptom
                GestureDetector(
                  onTap: () => context.go(AppRoutes.chat),
                  child: Container(
                    height: 50.w,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: Colors.transparent,
                      borderRadius: BorderRadius.circular(100.w),
                      border: Border.all(
                        color: isDark
                            ? Colors.white38
                            : const Color(0xFF0B0B12).withValues(alpha: 0.35),
                        width: 2.w,
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          'log a symptom or meal',
                          style: TextStyle(
                            color: isDark ? Colors.white : const Color(0xFF0B0B12),
                            fontSize: 15.sp,
                            fontWeight: FontWeight.w900,
                            fontFamily: 'SF Pro Rounded',
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          Gap.h14,

          // 4. Quests Card (Progress Checklist)
          Container(
            padding: EdgeInsets.all(16.w),
            decoration: BoxDecoration(
              color: scheme.cardBackground,
              borderRadius: BorderRadius.circular(28.w),
              border: Border.all(color: scheme.borderSubtle),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'baseline quest',
                          style: TextStyle(
                            color: scheme.textPrimary,
                            fontSize: 18.sp,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -0.5,
                            fontFamily: 'SF Pro Rounded',
                          ),
                        ),
                        Gap.h2,
                        Text(
                          '$completedCount of 2 done',
                          style: AppTextStyles.resolve(
                            AppTextRole.caption,
                            weight: AppTextWeight.semibold,
                          ).copyWith(color: scheme.textMuted),
                        ),
                      ],
                    ),

                    // XP Badge
                    Container(
                      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.w),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0B0B12),
                        borderRadius: BorderRadius.circular(100.w),
                      ),
                      child: Text(
                        '${completedCount * 10} XP',
                        style: TextStyle(
                          color: const Color(0xFFC9FF3B),
                          fontSize: 12.sp,
                          fontWeight: FontWeight.w900,
                          fontFamily: 'SF Pro Rounded',
                        ),
                      ),
                    ),
                  ],
                ),
                Gap.h14,

                // Progress Bar
                ClipRRect(
                  borderRadius: BorderRadius.circular(100.w),
                  child: LinearProgressIndicator(
                    value: completedCount / 2,
                    minHeight: 10.w,
                    backgroundColor: scheme.surfaceSubtle,
                    valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFFC9FF3B)),
                  ),
                ),
                Gap.h10,

                // Quest Item 1: Meal Logs
                _buildQuestRow(
                  context: context,
                  title: 'scan or log 3 food meals ($mealCountClamped/$mealTarget)',
                  done: mealsDone,
                  onTap: () => openScannerAndProcessResult(context, 'food'),
                ),
                Divider(height: 1.w, color: scheme.borderSubtle),

                // Quest Item 2: Symptom Check-in
                _buildQuestRow(
                  context: context,
                  title: 'log 1 symptom check-in ($symptomCountClamped/$symptomTarget)',
                  done: symptomsDone,
                  onTap: () => context.go(AppRoutes.chat),
                ),
              ],
            ),
          ),
          Gap.h20,

          // 5. Footnote
          Center(
            child: Text(
              'just vibes from your logs. not medical advice.',
              style: TextStyle(
                color: scheme.textMuted,
                fontSize: 12.sp,
                fontWeight: FontWeight.w700,
                fontFamily: 'SF Pro Rounded',
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuestRow({
    required BuildContext context,
    required String title,
    required bool done,
    required VoidCallback onTap,
  }) {
    final scheme = context.appColorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12.w),
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: 12.w, horizontal: 4.w),
        child: Row(
          children: [
            Container(
              width: 28.w,
              height: 28.w,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10.w),
                color: done ? const Color(0xFFC9FF3B) : Colors.transparent,
                border: done ? null : Border.all(color: scheme.textMuted, width: 2.w),
              ),
              child: done ? Icon(LucideIcons.check, size: 16.w, color: const Color(0xFF0B0B12)) : null,
            ),
            Gap.w12,
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  color: done ? scheme.textMuted : scheme.textPrimary,
                  fontSize: 14.sp,
                  fontWeight: FontWeight.w800,
                  decoration: done ? TextDecoration.lineThrough : null,
                  fontFamily: 'SF Pro Rounded',
                ),
              ),
            ),
            Text(
              '+10 XP',
              style: TextStyle(
                color: done ? const Color(0xFF15803D) : scheme.textMuted,
                fontSize: 12.sp,
                fontWeight: FontWeight.w900,
                fontFamily: 'SF Pro Rounded',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
