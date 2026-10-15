import 'package:flutter/material.dart';
import 'package:gutgood/core/constants/app_sizes.dart';
import 'package:gutgood/core/constants/app_strings.dart';
import 'package:gutgood/core/models/user/selection_option.dart';
import 'package:gutgood/core/theme/app_color_scheme.dart';
import 'package:gutgood/core/theme/app_text_styles.dart';
import 'package:gutgood/core/widgets/gut_button.dart';
import 'package:gutgood/core/widgets/selection_option_card.dart';

/// Shared header used by the profile preference-selection screens.
class ProfileSelectionHeader extends StatelessWidget {
  const ProfileSelectionHeader({super.key, required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(title, style: AppTextStyles.displaySm),
      Gap.h10,
      Text(subtitle, style: AppTextStyles.bodyLg.copyWith(color: context.appColorScheme.textSecondary)),
    ],
  );
}

/// Multi-select card list matching the option layout used during onboarding.
class ProfileSelectionOptions extends StatelessWidget {
  const ProfileSelectionOptions({
    super.key,
    required this.options,
    required this.selectedValues,
    required this.onToggle,
  });

  final List<SelectionOption> options;
  final Set<String> selectedValues;
  final ValueChanged<String> onToggle;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Row(
        children: [
          Expanded(
            child: Text(
              AppStrings.selectAnyThatApply,
              style: context.bodySm.copyWith(
                color: context.appColorScheme.textSecondary,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          Gap.w8,
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 180),
            child: Container(
              key: ValueKey(selectedValues.length),
              padding: EdgeInsets.symmetric(horizontal: AppSizes.p10, vertical: AppSizes.p6),
              decoration: BoxDecoration(
                color: context.appColorScheme.surfaceSubtle,
                borderRadius: BorderRadius.circular(AppSizes.r100),
                border: Border.all(color: context.appColorScheme.borderSubtle),
              ),
              child: Text(
                '${selectedValues.length} ${AppStrings.selectedCount}',
                style: context.caption.copyWith(
                  color: context.appColorScheme.textSecondary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      ),
      Gap.h12,
      for (final option in options) ...[
        SelectionOptionCard(
          option: option,
          selected: selectedValues.contains(option.label),
          onTap: () => onToggle(option.label),
        ),
        Gap.h10,
      ],
    ],
  );
}

/// Shared save footer used by the profile preference-selection screens.
class ProfileSelectionFooter extends StatelessWidget {
  const ProfileSelectionFooter({super.key, required this.isLoading, required this.onSave});

  final bool isLoading;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(AppSizes.p24, AppSizes.p16, AppSizes.p24, AppSizes.p32),
    child: GutButton(label: AppStrings.saveChanges, isLoading: isLoading, onTap: onSave),
  );
}
