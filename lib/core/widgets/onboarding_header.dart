import 'package:flutter/material.dart';
import 'package:gutgood/core/constants/app_icons.dart';
import 'package:gutgood/core/constants/app_sizes.dart';
import 'package:gutgood/core/constants/app_strings.dart';
import 'package:gutgood/core/theme/app_color_scheme.dart';
import 'package:gutgood/core/theme/app_text_styles.dart';

class OnboardingHeader extends StatelessWidget {
  const OnboardingHeader({super.key, required this.currentStep, required this.totalSteps, required this.onBack, this.onSkip, this.showSkip = true, this.showBack = true});

  final int currentStep;
  final int totalSteps;
  final VoidCallback onBack;
  final VoidCallback? onSkip;
  final bool showSkip;
  final bool showBack;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColorScheme;
    return Padding(
      padding: EdgeInsets.fromLTRB(AppSizes.p24, AppSizes.p12, AppSizes.p24, AppSizes.p8),
      child: Column(
        children: [
          SizedBox(
            height: 44,
            child: Stack(
              alignment: Alignment.center,
              children: [
                if (showBack)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: IconButton(
                      onPressed: onBack,
                      tooltip: AppStrings.back,
                      icon: const Icon(AppIcons.arrowLeft),
                      style: IconButton.styleFrom(
                        foregroundColor: colors.textPrimary,
                        padding: EdgeInsets.zero,
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        visualDensity: VisualDensity.compact,
                      ),
                    ),
                  ),
                Center(
                  child: Text(
                    'STEP ${currentStep + 1} OF $totalSteps',
                    textAlign: TextAlign.center,
                    style: AppTextStyles.label.copyWith(color: colors.textMuted, letterSpacing: 1.1, fontWeight: FontWeight.w700),
                  ),
                ),
                if (showSkip && onSkip != null)
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: onSkip,
                      style: TextButton.styleFrom(minimumSize: const Size(56, 44), padding: EdgeInsets.zero),
                      child: Text(AppStrings.skip, style: AppTextStyles.label.copyWith(color: colors.textMuted)),
                    ),
                  ),
              ],
            ),
          ),
          Gap.h8,
          Row(
            children: List.generate(totalSteps, (index) {
              final isComplete = index <= currentStep;
              return Expanded(
                child: Padding(
                  padding: EdgeInsets.only(right: index == totalSteps - 1 ? 0 : AppSizes.p4),
                  child: Container(
                    height: 4,
                    decoration: BoxDecoration(color: isComplete ? colors.textPrimary : colors.border, borderRadius: BorderRadius.circular(AppSizes.r100)),
                  ),
                ),
              );
            }),
          ),
        ],
      ),
    );
  }
}
