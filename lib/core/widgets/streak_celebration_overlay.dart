import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:gutgood/core/constants/app_assets.dart';
import 'package:gutgood/core/constants/app_sizes.dart';
import 'package:gutgood/core/constants/app_strings.dart';
import 'package:gutgood/core/theme/app_color_scheme.dart';
import 'package:gutgood/core/theme/app_palette.dart';
import 'package:gutgood/core/theme/app_text_styles.dart';
import 'package:gutgood/core/utils/accessibility_motion.dart';
import 'package:gutgood/core/utils/accessibility_motion_animate.dart';
import 'package:gutgood/core/widgets/gut_button.dart';
import 'package:lottie/lottie.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class StreakCelebrationOverlay extends StatefulWidget {
  const StreakCelebrationOverlay({super.key, required this.streak, this.bestStreak = 0, required this.onDismiss});
  final int streak;
  final int bestStreak;
  final VoidCallback onDismiss;

  @override
  State<StreakCelebrationOverlay> createState() => _StreakCelebrationOverlayState();
}

class _StreakCelebrationOverlayState extends State<StreakCelebrationOverlay> with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late AnimationController _lottieController;
  Timer? _lottieTimer;
  bool _reduceMotion = false;
  bool _motionPreferenceInitialized = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _lottieController = AnimationController(vsync: this);
    _lottieController.addStatusListener((status) {
      if (status == AnimationStatus.completed && !_reduceMotion) {
        _lottieController.repeat(min: 0.58, max: 1.0, reverse: false);
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncMotionPreference();
  }

  @override
  void didChangeAccessibilityFeatures() => _syncMotionPreference(rebuild: true);

  void _syncMotionPreference({bool rebuild = false}) {
    final reduceMotion = AccessibilityMotion.shouldReduceMotion(context);
    if (_motionPreferenceInitialized && reduceMotion == _reduceMotion) {
      return;
    }

    _motionPreferenceInitialized = true;
    _reduceMotion = reduceMotion;
    if (reduceMotion) {
      _lottieTimer?.cancel();
      _lottieController
        ..stop()
        ..value = 0.58;
    } else {
      _scheduleLottieAnimation();
    }
    if (rebuild && mounted) {
      setState(() {});
    }
  }

  void _scheduleLottieAnimation() {
    _lottieTimer?.cancel();
    _lottieTimer = Timer(const Duration(milliseconds: 400), () {
      if (mounted && !_reduceMotion && _lottieController.duration != null) {
        _lottieController.forward();
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _lottieController.dispose();
    _lottieTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.appColorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final backgroundColor = isDark ? AppPalette.black : AppPalette.white;
    final surfaceColor = isDark ? AppPalette.darkSecondary : AppPalette.gray50;
    final foregroundColor = isDark ? AppPalette.white : AppPalette.black;
    final systemUiStyle = SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
      statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
      systemNavigationBarColor: backgroundColor,
      systemNavigationBarDividerColor: Colors.transparent,
      systemNavigationBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
    );
    final bestStreak = widget.bestStreak > widget.streak ? widget.bestStreak : widget.streak;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: systemUiStyle,
      child: Material(
        color: Colors.transparent,
        child: ColoredBox(
          color: backgroundColor,
          child: SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final contentHeight = (constraints.maxHeight - AppSizes.p24).clamp(0.0, 660.0).toDouble();
                final compact = contentHeight < 480;
                const flameSize = 106.0;

                return Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 520),
                    child: SizedBox(
                      height: contentHeight,
                      width: double.infinity,
                      child: Padding(
                        padding: EdgeInsets.symmetric(horizontal: compact ? AppSizes.p20 : AppSizes.p32, vertical: compact ? AppSizes.p12 : AppSizes.p24),
                        child: Column(
                          children: [
                            Expanded(
                              child: SingleChildScrollView(
                                child: Padding(
                                  padding: EdgeInsets.only(top: compact ? AppSizes.p8 : AppSizes.p16),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      SizedBox(
                                        width: flameSize,
                                        height: flameSize,
                                        child: Lottie.asset(
                                          AppAssets.streakAnimation,
                                          controller: _lottieController,
                                          onLoaded: (composition) {
                                            _lottieController.duration = composition.duration;
                                            if (_reduceMotion) {
                                              _lottieController.value = 0.58;
                                            } else {
                                              _lottieController.forward(from: 50 / composition.endFrame);
                                            }
                                          },
                                        ),
                                      ),
                                      Gap.h20,
                                      Text(
                                        'YOUR MOMENTUM',
                                        style: AppTextStyles.resolve(
                                          AppTextRole.label,
                                          weight: AppTextWeight.semibold,
                                          letterSpacing: 0.65,
                                        ).copyWith(color: colorScheme.textMuted),
                                      ),
                                      Gap.h8,
                                      Text(
                                        '${widget.streak}',
                                        style: AppTextStyles.fromSize(
                                          compact
                                              ? AppTextRole.metricDisplay.fontSize
                                              : AppTextRole.metricHero.fontSize,
                                          weight: AppTextWeight.bold,
                                          tabularFigures: true,
                                        ).copyWith(color: colorScheme.textPrimary),
                                      ).animateRespectingAccessibility(context).scale(delay: 250.ms, duration: 500.ms, curve: Curves.elasticOut),
                                      Gap.h4,
                                      Text(
                                        widget.streak == 1 ? 'DAY IN A ROW' : 'DAYS IN A ROW',
                                        style: AppTextStyles.resolve(
                                          AppTextRole.label,
                                          weight: AppTextWeight.semibold,
                                          letterSpacing: 0.65,
                                        ).copyWith(color: colorScheme.textPrimary),
                                      ),
                                      Gap.h12,
                                      Padding(
                                        padding: EdgeInsets.symmetric(horizontal: AppSizes.p8),
                                        child: Text(
                                          AppStrings.streakQuote,
                                          textAlign: TextAlign.center,
                                          style: context.body.copyWith(color: colorScheme.textSecondary),
                                        ),
                                      ),
                                      Gap.h24,
                                      _StreakWeekProgress(streak: widget.streak),
                                      Gap.h12,
                                      Container(
                                        padding: EdgeInsets.symmetric(horizontal: AppSizes.p16, vertical: AppSizes.p14),
                                        decoration: BoxDecoration(
                                          color: surfaceColor,
                                          borderRadius: BorderRadius.circular(AppSizes.r16),
                                          border: Border.all(color: colorScheme.borderSubtle),
                                        ),
                                        child: Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                'LONGEST STREAK',
                                                style: AppTextStyles.resolve(
                                                  AppTextRole.label,
                                                  weight: AppTextWeight.semibold,
                                                  letterSpacing: 0.65,
                                                ).copyWith(color: colorScheme.textMuted),
                                              ),
                                            ),
                                            Text('$bestStreak ${bestStreak == 1 ? 'day' : 'days'}', style: context.bodyBold.copyWith(color: colorScheme.textPrimary)),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            GutButton(
                              label: AppStrings.continueAction,
                              onTap: widget.onDismiss,
                              color: foregroundColor,
                              textColor: backgroundColor,
                              borderRadius: AppSizes.r16,
                            ).animateRespectingAccessibility(context).fadeIn(delay: 600.ms).scale(begin: const Offset(0.96, 0.96), end: const Offset(1, 1)),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _StreakWeekProgress extends StatelessWidget {
  const _StreakWeekProgress({required this.streak});

  final int streak;

  @override
  Widget build(BuildContext context) {
    const weekdays = ['S', 'M', 'T', 'W', 'T', 'F', 'S'];
    final colorScheme = context.appColorScheme;
    final todayIndex = DateTime.now().weekday % 7;
    final activeDays = streak.clamp(0, todayIndex + 1).toInt();
    final firstActiveDay = todayIndex - activeDays + 1;

    return Semantics(
      label: 'This week’s streak progress',
      value: '$activeDays-day current streak through today',
      child: Column(
        children: [
          Container(
            padding: EdgeInsets.symmetric(horizontal: AppSizes.p16, vertical: AppSizes.p16),
            decoration: BoxDecoration(
              color: Theme.of(context).brightness == Brightness.dark ? AppPalette.darkSecondary : AppPalette.white,
              borderRadius: BorderRadius.circular(AppSizes.r20),
              border: Border.all(color: colorScheme.borderSubtle),
            ),
            child: Column(
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'THIS WEEK',
                    style: AppTextStyles.resolve(
                      AppTextRole.label,
                      weight: AppTextWeight.semibold,
                      letterSpacing: 0.65,
                    ).copyWith(color: colorScheme.textMuted),
                  ),
                ),
                Gap.h16,
                Row(
                  children: [
                    for (final day in weekdays)
                      Expanded(
                        child: Text(
                          day,
                          textAlign: TextAlign.center,
                          style: AppTextStyles.resolve(
                            AppTextRole.caption,
                            weight: AppTextWeight.semibold,
                          ).copyWith(color: colorScheme.textMuted),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    for (var dayIndex = 0; dayIndex < weekdays.length; dayIndex++)
                      Expanded(
                        child: Center(
                          child: _StreakDayDot(active: activeDays > 0 && dayIndex >= firstActiveDay && dayIndex <= todayIndex, isToday: dayIndex == todayIndex),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StreakDayDot extends StatelessWidget {
  const _StreakDayDot({required this.active, required this.isToday});

  final bool active;
  final bool isToday;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final colorScheme = context.appColorScheme;
    final fill = active
        ? colorScheme.textPrimary
        : isToday
        ? (isDark ? AppPalette.gray700 : AppPalette.gray200)
        : isDark
        ? AppPalette.gray700
        : AppPalette.gray100;

    return Container(
      width: 28,
      height: 28,
      decoration: BoxDecoration(color: fill, shape: BoxShape.circle),
      alignment: Alignment.center,
      child: active ? Icon(LucideIcons.check, color: isDark ? AppPalette.black : AppPalette.white, size: 14) : const SizedBox.shrink(),
    );
  }
}
