import 'package:flutter/material.dart';
import 'package:gutgood/core/theme/app_text_styles.dart';
import 'package:gutgood/core/utils/responsive.dart';

/// Shared tag treatment used by product and symptom detail headers.
class ProductDetailHeaderTag extends StatelessWidget {
  const ProductDetailHeaderTag({
    super.key,
    required this.label,
    required this.color,
    this.icon,
    this.uppercaseLabel = false,
  });

  final String label;
  final Color color;
  final IconData? icon;
  final bool uppercaseLabel;

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.1),
      borderRadius: BorderRadius.circular(6.r),
      border: Border.all(color: color.withValues(alpha: 0.2)),
    ),
    child: Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 4.w,
      children: [
        if (icon != null) Icon(icon, size: 12.sp, color: color),
        Text(
          uppercaseLabel ? label.toUpperCase() : label,
          softWrap: true,
          style: AppTextStyles.resolve(
                AppTextRole.caption,
                display: false,
                weight: AppTextWeight.semibold,
                height: 1.2,
              )
              .copyWith(
                color: color,
              ),
        ),
      ],
    ),
  );
}
