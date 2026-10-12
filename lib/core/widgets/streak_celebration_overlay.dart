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
    final glowColor = isDark ? AppPalette.orange : AppPalette.white;
    final glowAlpha = isDark ? 0.14 : 0.8;
    final backgroundColors = isDark
        ? const [Color(0xFF0A0908), Color(0xFF15110D), Color(0xFF21170F)]
        : const [Color(0xFFFFFCF9), Color(0xFFFFF6EB), Color(0xFFFFEAD0)];
    final systemUiStyle = SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
      statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
      systemNavigationBarColor: backgroundColors.last,
      systemNavigationBarDividerColor: Colors.transparent,
      systemNavigationBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
    );
    final bestStreak = widget.bestStreak > widget.streak
        ? widget.bestStreak
        : widget.streak;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: systemUiStyle,
      child: Material(
        color: Colors.transparent,
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: backgroundColors,
              stops: const [0, 0.58, 1],
            ),
          ),
          child: SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final contentHeight = (constraints.maxHeight - AppSizes.p24)
                    .clamp(0.0, 660.0)
                    .toDouble();
                final compact = contentHeight < 480;
                final flameSize = compact ? 82.0 : 106.0;

                return Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 520),
                    child: SizedBox(
                      height: contentHeight,
                      width: double.infinity,
                      child: Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: compact ? AppSizes.p20 : AppSizes.p32,
                          vertical: compact ? AppSizes.p12 : AppSizes.p24,
                        ),
                        child: Column(
                          children: [
                            Expanded(
                              child: SingleChildScrollView(
                                child: Padding(
                                  padding: EdgeInsets.only(
                                    top: compact ? AppSizes.p8 : AppSizes.p24,
                                  ),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      // Keep the existing Lottie asset and playback behavior.
                                      Container(
                                        width: flameSize * 1.3,
                                        height: flameSize * 1.3,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          gradient: RadialGradient(
                                            colors: [
                                              glowColor.withValues(alpha: glowAlpha),
                                              glowColor.withValues(alpha: 0),
                                            ],
                                          ),
                                        ),
                                        child: Lottie.asset(
                                          AppAssets.streakAnimation,
                                          height: flameSize,
                                          width: flameSize,
                                          controller: _lottieController,
                                          onLoaded: (composition) {
                                            _lottieController.duration = composition.duration;
                                            if (_reduceMotion) {
                                              _lottieController.value = 0.58;
                                            } else {
                                              _lottieController.forward(
                                                from: 50 / composition.endFrame,
                                              );
                                            }
                                          },
                                        ),
                                      ),
                                      Text(
                                        '${widget.streak}',
                                        style: AppTextStyles.displayLg.copyWith(
                                          color: colorScheme.textPrimary,
                                          fontSize: compact ? AppSizes.s40 * 1.25 : AppSizes.s40 * 1.5,
                                          height: 1,
                                        ),
                                      )
                                          .animateRespectingAccessibility(context)
                                          .scale(
                                            delay: 250.ms,
                                            duration: 500.ms,
                                            curve: Curves.elasticOut,
                                          ),
                                      Gap.h4,
                                      Text(
                                        widget.streak == 1 ? 'Day Streak' : 'Days Streak',
                                        style: context.bodyBold.copyWith(
                                          color: colorScheme.textPrimary,
                                          fontSize: AppSizes.s16,
                                        ),
                                      ),
                                      Gap.h8,
                                      Padding(
                                        padding: EdgeInsets.symmetric(horizontal: AppSizes.p8),
                                        child: Text(
                                          AppStrings.streakQuote,
                                          textAlign: TextAlign.center,
                                          style: context.body.copyWith(
                                            color: colorScheme.textSecondary,
                                          ),
                                        ),
                                      ),
                                      Gap.h24,
                                      _StreakWeekProgress(streak: widget.streak),
                                      Gap.h12,
                                      Text(
                                        'Longest streak: $bestStreak ${bestStreak == 1 ? 'day' : 'days'}',
                                        style: context.caption.copyWith(
                                          color: colorScheme.textMuted,
                                          fontSize: AppSizes.s12,
                                        ),
                                      ),
                                    ],
                                ),
                              ),
                            ),
                          ),
                          DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [Color(0xFFF58216), Color(0xFFF4A000)],
                              ),
                              borderRadius: BorderRadius.circular(AppSizes.r10),
                            ),
                            child: GutButton(
                              label: AppStrings.continueAction,
                              onTap: widget.onDismiss,
                              color: Colors.transparent,
                              textColor: AppPalette.white,
                              borderRadius: AppSizes.r10,
                              isSmall: true,
                            ),
                          )
                              .animateRespectingAccessibility(context)
                              .fadeIn(delay: 600.ms)
                              .scale(
                                begin: const Offset(0.96, 0.96),
                                end: const Offset(1, 1),
                              ),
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
      child: Column(
        children: [
          Row(
            children: [
              for (final day in weekdays)
                Expanded(
                  child: Text(
                    day,
                    textAlign: TextAlign.center,
                    style: context.caption.copyWith(
                      color: colorScheme.textMuted,
                      fontSize: AppSizes.s12,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              for (var dayIndex = 0; dayIndex < weekdays.length; dayIndex++)
                Expanded(
                  child: Center(
                    child: _StreakDayDot(
                      active: activeDays > 0 && dayIndex >= firstActiveDay && dayIndex <= todayIndex,
                      isToday: dayIndex == todayIndex,
                    ),
                  ),
                ),
            ],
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
    final fill = active
        ? AppPalette.orange
        : isToday
            ? context.appColorScheme.softWarning
            : isDark
                ? AppPalette.gray700
                : AppPalette.gray200;

    return Container(
      width: 28,
      height: 28,
      decoration: BoxDecoration(color: fill, shape: BoxShape.circle),
      alignment: Alignment.center,
      child: active
          ? const Icon(LucideIcons.check, color: AppPalette.white, size: 14)
          : const SizedBox.shrink(),
    );
  }
}
