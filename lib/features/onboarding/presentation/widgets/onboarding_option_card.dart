import 'package:flutter/material.dart';
import 'package:gutgood/core/constants/app_icons.dart';
import 'package:gutgood/core/constants/app_sizes.dart';
import 'package:gutgood/core/models/user/selection_option.dart';
import 'package:gutgood/core/theme/app_color_scheme.dart';
import 'package:gutgood/core/theme/app_text_styles.dart';
import 'package:gutgood/core/utils/haptic_helper.dart';

class OnboardingOptionCard extends StatelessWidget {
  const OnboardingOptionCard({
    super.key,
    required this.option,
    required this.selected,
    required this.onTap,
  });

  final SelectionOption option;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColorScheme;
    final foreground = selected ? colors.cardBackground : colors.textPrimary;

    void handleTap() {
      HapticHelper.selection();
      onTap();
    }

    return Semantics(
      label: option.label,
      button: true,
      selected: selected,
      onTap: handleTap,
      excludeSemantics: true,
      child: Material(
        color: selected ? colors.textPrimary : colors.cardBackground,
        borderRadius: BorderRadius.circular(AppSizes.r18),
        child: InkWell(
          onTap: handleTap,
          borderRadius: BorderRadius.circular(AppSizes.r18),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            constraints: const BoxConstraints(minHeight: 72),
            padding: EdgeInsets.symmetric(
              horizontal: AppSizes.p14,
              vertical: AppSizes.p12,
            ),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppSizes.r18),
              border: Border.all(
                color: selected ? colors.textPrimary : colors.border,
                width: selected ? 1.5 : 1,
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  width: AppSizes.w42,
                  height: AppSizes.w42,
                  decoration: BoxDecoration(
                    color: selected
                        ? colors.cardBackground.withAlpha(24)
                        : colors.surfaceSubtle,
                    borderRadius: BorderRadius.circular(AppSizes.r14),
                  ),
                  child: Icon(
                    option.icon ?? AppIcons.target,
                    size: AppSizes.icon20,
                    color: foreground,
                  ),
                ),
                Gap.w12,
                Expanded(
                  child: Text(
                    option.label,
                    style: context.bodySm.copyWith(
                      color: foreground,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Gap.w12,
                Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: selected ? colors.cardBackground : Colors.transparent,
                    border: Border.all(
                      color: selected ? colors.cardBackground : colors.border,
                      width: 1.3,
                    ),
                  ),
                  child: selected
                      ? Icon(
                          AppIcons.check,
                          size: 14,
                          color: colors.textPrimary,
                        )
                      : null,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
