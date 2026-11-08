import 'package:flutter/material.dart';
import 'package:gutgood/core/theme/app_color_scheme.dart';
import 'package:gutgood/core/theme/app_text_styles.dart';
import 'package:gutgood/core/utils/accessibility_motion.dart';
import 'package:gutgood/core/utils/responsive.dart';

/// Compact, scrollable filter tabs with a shared pill treatment.
class AppPillTabBar extends StatelessWidget {
  const AppPillTabBar({
    super.key,
    required this.tabs,
    required this.selectedTab,
    required this.onChanged,
    this.padding = EdgeInsets.zero,
  });

  final List<String> tabs;
  final String selectedTab;
  final ValueChanged<String> onChanged;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final colors = context.appColorScheme;
    final selectedColor = colors.textPrimary;
    final selectedTextColor = colors.cardBackground;
    final inactiveTextColor = isDark
        ? const Color(0xFFD0D2DA)
        : const Color(0xFF555866);
    final inactiveBorderColor = isDark
        ? const Color(0xFF3A3C44)
        : const Color(0xFFD7D9E1);

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      padding: padding,
      clipBehavior: Clip.none,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var index = 0; index < tabs.length; index++) ...[
            if (index > 0) SizedBox(width: 6.w),
            _PillTab(
              label: tabs[index],
              selected: tabs[index] == selectedTab,
              selectedColor: selectedColor,
              selectedTextColor: selectedTextColor,
              inactiveBorderColor: inactiveBorderColor,
              inactiveTextColor: inactiveTextColor,
              onTap: () => onChanged(tabs[index]),
            ),
          ],
        ],
      ),
    );
  }
}

class _PillTab extends StatelessWidget {
  const _PillTab({
    required this.label,
    required this.selected,
    required this.selectedColor,
    required this.selectedTextColor,
    required this.inactiveBorderColor,
    required this.inactiveTextColor,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color selectedColor;
  final Color selectedTextColor;
  final Color inactiveBorderColor;
  final Color inactiveTextColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
      label: label,
      button: true,
      selected: selected,
      onTap: onTap,
      excludeSemantics: true,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(100.w),
          // The visible pill is shorter than its 44px tap target. The default
          // Material overlay therefore bleeds beyond the pill on press. Keep
          // the generous hit area and animated selection without the outer
          // splash/highlight halo.
          splashFactory: NoSplash.splashFactory,
          overlayColor: WidgetStateProperty.resolveWith(
            (_) => Colors.transparent,
          ),
          child: SizedBox(
            height: 44,
            child: Center(
              child: AnimatedContainer(
                duration: AccessibilityMotion.duration(context, const Duration(milliseconds: 180)),
                curve: Curves.easeOut,
                height: 36,
                alignment: Alignment.center,
                padding: EdgeInsets.symmetric(horizontal: 16.w),
                decoration: BoxDecoration(
                  color: selected ? selectedColor : Colors.transparent,
                  borderRadius: BorderRadius.circular(100.w),
                  border: selected ? null : Border.all(color: inactiveBorderColor, width: 1.w),
                ),
                child: Text(
                  label,
                  style: AppTextStyles.resolve(
                    AppTextRole.label,
                    weight: selected ? AppTextWeight.bold : AppTextWeight.semibold,
                  ).copyWith(color: selected ? selectedTextColor : inactiveTextColor),
                ),
              ),
            ),
          ),
        ),
      ),
    );
}
