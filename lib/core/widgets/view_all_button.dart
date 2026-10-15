import 'package:flutter/material.dart';
import 'package:gutgood/core/constants/app_sizes.dart';
import 'package:gutgood/core/constants/app_strings.dart';
import 'package:gutgood/core/theme/app_text_styles.dart';
import 'package:gutgood/core/theme/insight_theme.dart';
import 'package:gutgood/core/utils/responsive.dart';

/// Compact, consistent action used to open the full list behind a section.
class ViewAllButton extends StatelessWidget {
  const ViewAllButton({super.key, required this.onPressed, this.semanticLabel});

  final VoidCallback onPressed;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final theme = context.insightTheme;
    final radius = BorderRadius.circular(100.w);

    return Semantics(
      button: true,
      label: semanticLabel ?? AppStrings.viewAll,
      onTap: onPressed,
      excludeSemantics: true,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onPressed,
          borderRadius: radius,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
            child: Center(
              child: Container(
                padding: EdgeInsets.symmetric(horizontal: 11.w, vertical: 6.w),
                decoration: BoxDecoration(
                  color: theme.card,
                  border: Border.all(color: theme.border),
                  borderRadius: radius,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      AppStrings.viewAll,
                      maxLines: 1,
                      style: AppTextStyles.resolve(
                        AppTextRole.caption2,
                        display: false,
                        weight: AppTextWeight.semibold,
                      ).copyWith(color: theme.textSecondary),
                    ),
                    Gap.w3,
                    Icon(
                      Icons.arrow_forward_rounded,
                      size: 12.w,
                      color: theme.textSecondary,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
