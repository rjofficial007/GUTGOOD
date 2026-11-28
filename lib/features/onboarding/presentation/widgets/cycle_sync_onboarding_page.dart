import 'package:cupertino_ui/cupertino_ui.dart' as cupertino;
import 'package:flutter_animate/flutter_animate.dart';
import 'package:gutgood/core/constants/app_icons.dart';
import 'package:gutgood/core/constants/app_sizes.dart';
import 'package:gutgood/core/constants/app_strings.dart';
import 'package:gutgood/core/theme/app_color_scheme.dart';
import 'package:gutgood/core/theme/app_text_styles.dart';
import 'package:gutgood/core/utils/accessibility_motion_animate.dart';
import 'package:gutgood/core/widgets/widgets.dart';
import 'package:material_ui/material_ui.dart';

class CycleSyncOnboardingPage extends StatelessWidget {
  const CycleSyncOnboardingPage({super.key, required this.cycleSyncEnabled, required this.selectedCyclePhase, required this.cyclePhases, required this.onToggleEnabled, required this.onPhaseSelected});

  final bool cycleSyncEnabled;
  final String selectedCyclePhase;
  final List<String> cyclePhases;
  final ValueChanged<bool> onToggleEnabled;
  final ValueChanged<String> onPhaseSelected;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => SingleChildScrollView(
      padding: EdgeInsets.symmetric(horizontal: AppSizes.p24),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: constraints.maxHeight),
        child: IntrinsicHeight(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Gap.h16,
              Text(AppStrings.bodyRhythm, style: context.displaySm).animateRespectingAccessibility(context).fadeIn(duration: const Duration(milliseconds: 400)).slideY(begin: 0.2, end: 0),
              Gap.h10,
              Text(
                AppStrings.bodyRhythmSubtitle,
                style: context.bodyLg.copyWith(color: context.appColorScheme.textSecondary),
              ).animateRespectingAccessibility(context).fadeIn(delay: const Duration(milliseconds: 100), duration: const Duration(milliseconds: 400)).slideY(begin: 0.2, end: 0),
              Gap.h32,
              Container(
                padding: EdgeInsets.all(AppSizes.p20),
                decoration: BoxDecoration(
                  color: context.appColorScheme.elevatedSurface,
                  borderRadius: BorderRadius.circular(AppSizes.r18),
                  border: Border.all(color: context.appColorScheme.borderSubtle),
                ),
                child: Row(
                  children: [
                    Container(
                      width: AppSizes.w42,
                      height: AppSizes.w42,
                      decoration: BoxDecoration(color: context.appColorScheme.border.withAlpha(77), borderRadius: BorderRadius.circular(AppSizes.r14)),
                      child: Icon(AppIcons.flower, color: context.appColorScheme.textPrimary, size: AppSizes.icon20),
                    ),
                    Gap.w14,
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(AppStrings.cycleSync, style: context.bodyBold.copyWith(fontSize: 14)),
                          Text(AppStrings.personalizeInsightsPhase, style: context.bodySm.copyWith(color: context.appColorScheme.textMuted)),
                        ],
                      ),
                    ),
                    SizedBox(
                      key: const ValueKey('cycle-sync-switch-target'),
                      height: 44,
                      child: cupertino.CupertinoSwitch(
                        value: cycleSyncEnabled,
                        onChanged: onToggleEnabled,
                        thumbColor: context.appColorScheme.cardBackground,
                        activeTrackColor: context.appColorScheme.textPrimary,
                        inactiveThumbColor: context.appColorScheme.cardBackground,
                        inactiveTrackColor: context.appColorScheme.border,
                      ),
                    ),
                  ],
                ),
              ).animateRespectingAccessibility(context).fadeIn(delay: const Duration(milliseconds: 200), duration: const Duration(milliseconds: 500)).slideY(begin: 0.1, end: 0),
              if (cycleSyncEnabled) ...[
                Gap.h32,
                Text(AppStrings.selectCyclePhase, style: context.bodyBold).animateRespectingAccessibility(context).fadeIn(duration: const Duration(milliseconds: 300)),
                Gap.h16,
                Wrap(
                  spacing: AppSizes.p10,
                  runSpacing: AppSizes.p10,
                  children: cyclePhases.map((phase) {
                    final isSelected = selectedCyclePhase == phase;
                    return GutChip(icon: AppIcons.flower, label: phase, isSelected: isSelected, onTap: () => onPhaseSelected(phase));
                  }).toList(),
                ).animateRespectingAccessibility(context).fadeIn(delay: const Duration(milliseconds: 100), duration: const Duration(milliseconds: 400)),
              ],
              const Spacer(),
              Padding(
                padding: EdgeInsets.symmetric(vertical: AppSizes.p20),
                child: Text(AppStrings.cycleSyncHormonalPatterns, style: context.caption.copyWith(color: context.appColorScheme.textMuted)),
              ).animateRespectingAccessibility(context).fadeIn(delay: const Duration(milliseconds: 600)),
            ],
          ),
        ),
      ),
    ),
  );
}
