import 'package:flutter/material.dart';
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
            padding: EdgeInsets.all(AppSizes.p14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppSizes.r18),
              border: Border.all(
                color: selected ? colors.textPrimary : colors.border,
                width: selected ? 1.5 : 1,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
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
                        option.icon ?? Icons.circle_outlined,
                        size: AppSizes.icon20,
                        color: foreground,
                      ),
                    ),
                    const Spacer(),
                    Container(
                      width: 22,
                      height: 22,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: selected
                            ? colors.cardBackground
                            : Colors.transparent,
                        border: Border.all(
                          color: selected
                              ? colors.cardBackground
                              : colors.border,
                          width: 1.3,
                        ),
                      ),
                      child: selected
                          ? Icon(
                              Icons.check_rounded,
                              size: 15,
                              color: colors.textPrimary,
                            )
                          : null,
                    ),
                  ],
                ),
                const Spacer(),
                Text(
                  option.label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: context.bodySm.copyWith(
                    color: foreground,
                    fontWeight: FontWeight.w600,
                    height: 1.15,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
