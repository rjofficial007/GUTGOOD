import 'package:flutter/cupertino.dart' as cupertino;
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:gutgood/core/constants/app_icons.dart';
import 'package:gutgood/core/constants/app_sizes.dart';
import 'package:gutgood/core/constants/app_strings.dart';
import 'package:gutgood/core/models/user/selection_option.dart';
import 'package:gutgood/core/theme/app_color_scheme.dart';
import 'package:gutgood/core/theme/app_text_styles.dart';
import 'package:gutgood/core/utils/accessibility_motion_animate.dart';
import 'package:gutgood/features/onboarding/presentation/widgets/onboarding_option_card.dart';

class CycleSyncOnboardingPage extends StatelessWidget {
  const CycleSyncOnboardingPage({
    super.key,
    required this.cycleSyncEnabled,
    required this.selectedCyclePhase,
    required this.cyclePhases,
    required this.onToggleEnabled,
    required this.onPhaseSelected,
  });

  final bool cycleSyncEnabled;
  final String selectedCyclePhase;
  final List<String> cyclePhases;
  final ValueChanged<bool> onToggleEnabled;
  final ValueChanged<String> onPhaseSelected;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        AppSizes.p24,
        AppSizes.p16,
        AppSizes.p24,
        AppSizes.p24,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(AppStrings.bodyRhythm, style: context.displaySm)
              .animateRespectingAccessibility(context)
              .fadeIn(duration: 400.ms)
              .slideY(begin: 0.16, end: 0),
          Gap.h10,
          Text(
                AppStrings.bodyRhythmSubtitle,
                style: context.bodyLg.copyWith(
                  color: context.appColorScheme.textSecondary,
                ),
              )
              .animateRespectingAccessibility(context)
              .fadeIn(delay: 100.ms, duration: 400.ms),
          Gap.h24,
          _CycleSyncToggleCard(
                enabled: cycleSyncEnabled,
                onChanged: onToggleEnabled,
              )
              .animateRespectingAccessibility(context)
              .fadeIn(delay: 150.ms, duration: 350.ms)
              .slideY(begin: 0.08, end: 0),
          if (cycleSyncEnabled) ...[
            Gap.h24,
            Text(AppStrings.selectCyclePhase, style: context.bodyBold),
            Gap.h12,
            GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: cyclePhases.length,
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: constraints.maxWidth >= 560 ? 3 : 2,
                    crossAxisSpacing: AppSizes.p10,
                    mainAxisSpacing: AppSizes.p10,
                    childAspectRatio: 1.38,
                  ),
                  itemBuilder: (context, index) {
                    final phase = cyclePhases[index];
                    return OnboardingOptionCard(
                      option: SelectionOption(
                        label: phase,
                        icon: AppIcons.flower,
                      ),
                      selected: selectedCyclePhase == phase,
                      onTap: () => onPhaseSelected(phase),
                    );
                  },
                )
                .animateRespectingAccessibility(context)
                .fadeIn(delay: 100.ms, duration: 350.ms),
          ],
          Gap.h20,
          Container(
                padding: EdgeInsets.all(AppSizes.p14),
                decoration: BoxDecoration(
                  color: context.appColorScheme.surfaceSubtle,
                  borderRadius: BorderRadius.circular(AppSizes.r16),
                  border: Border.all(
                    color: context.appColorScheme.borderSubtle,
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.info_outline_rounded,
                      size: AppSizes.icon16,
                      color: context.appColorScheme.textMuted,
                    ),
                    Gap.w10,
                    Expanded(
                      child: Text(
                        AppStrings.cycleSyncHormonalPatterns,
                        style: context.caption.copyWith(
                          color: context.appColorScheme.textMuted,
                        ),
                      ),
                    ),
                  ],
                ),
              )
              .animateRespectingAccessibility(context)
              .fadeIn(delay: 250.ms, duration: 350.ms),
        ],
      ),
    ),
  );
}

class _CycleSyncToggleCard extends StatelessWidget {
  const _CycleSyncToggleCard({required this.enabled, required this.onChanged});

  final bool enabled;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColorScheme;
    return Container(
      padding: EdgeInsets.all(AppSizes.p14),
      decoration: BoxDecoration(
        color: colors.elevatedSurface,
        borderRadius: BorderRadius.circular(AppSizes.r20),
        border: Border.all(
          color: enabled
              ? colors.textPrimary.withAlpha(70)
              : colors.borderSubtle,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: AppSizes.w42,
            height: AppSizes.w42,
            decoration: BoxDecoration(
              color: colors.surfaceSubtle,
              borderRadius: BorderRadius.circular(AppSizes.r14),
            ),
            child: Icon(
              AppIcons.flower,
              color: colors.textPrimary,
              size: AppSizes.icon20,
            ),
          ),
          Gap.w14,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(AppStrings.cycleSync, style: context.bodyBold),
                Gap.h4,
                Text(
                  AppStrings.cycleSyncSubtitle,
                  style: context.bodySm.copyWith(color: colors.textMuted),
                ),
              ],
            ),
          ),
          SizedBox(
            key: const ValueKey('cycle-sync-switch-target'),
            height: 44,
            child: cupertino.CupertinoSwitch(
              value: enabled,
              onChanged: onChanged,
              thumbColor: colors.cardBackground,
              activeTrackColor: colors.textPrimary,
              inactiveThumbColor: colors.cardBackground,
              inactiveTrackColor: colors.border,
            ),
          ),
        ],
      ),
    );
  }
}
