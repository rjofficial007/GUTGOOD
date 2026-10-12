import 'package:flutter/material.dart';
import 'package:gutgood/core/constants/app_icons.dart';
import 'package:gutgood/core/constants/app_sizes.dart';
import 'package:gutgood/core/constants/app_strings.dart';
import 'package:gutgood/core/theme/app_color_scheme.dart';
import 'package:gutgood/core/theme/app_text_styles.dart';

class OnboardingHeader extends StatelessWidget {
  const OnboardingHeader({
    super.key,
    required this.currentStep,
    required this.totalSteps,
    required this.onBack,
    this.onSkip,
    this.showSkip = true,
    this.showBack = true,
  });

  final int currentStep;
  final int totalSteps;
  final VoidCallback onBack;
  final VoidCallback? onSkip;
  final bool showSkip;
  final bool showBack;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColorScheme;
    final progress = totalSteps == 0
        ? 0.0
        : ((currentStep + 1) / totalSteps).clamp(0.0, 1.0);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSizes.p16,
        AppSizes.p8,
        AppSizes.p16,
        AppSizes.p12,
      ),
      child: Column(
        children: [
          SizedBox(
            height: 44,
            child: Row(
              children: [
                SizedBox(
                  width: 44,
                  child: showBack
                      ? IconButton(
                          onPressed: onBack,
                          tooltip: AppStrings.back,
                          icon: const Icon(AppIcons.arrowLeft),
                          style: IconButton.styleFrom(
                            foregroundColor: colors.textPrimary,
                            backgroundColor: colors.surfaceSubtle,
                          ),
                        )
                      : null,
                ),
                Expanded(
                  child: Text(
                    'STEP ${currentStep + 1} OF $totalSteps',
                    textAlign: TextAlign.center,
                    style: AppTextStyles.label.copyWith(
                      color: colors.textMuted,
                      letterSpacing: 1.1,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                SizedBox(
                  width: 56,
                  child: showSkip && onSkip != null
                      ? TextButton(
                          onPressed: onSkip,
                          style: TextButton.styleFrom(
                            minimumSize: const Size(56, 44),
                            padding: EdgeInsets.zero,
                          ),
                          child: Text(
                            AppStrings.skip,
                            style: AppTextStyles.label.copyWith(
                              color: colors.textMuted,
                            ),
                          ),
                        )
                      : null,
                ),
              ],
            ),
          ),
          Gap.h8,
          ClipRRect(
            borderRadius: BorderRadius.circular(AppSizes.r100),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 4,
              backgroundColor: colors.border,
              valueColor: AlwaysStoppedAnimation(colors.textPrimary),
            ),
          ),
        ],
      ),
    );
  }
}
