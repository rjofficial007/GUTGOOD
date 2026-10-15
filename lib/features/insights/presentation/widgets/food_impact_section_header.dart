import 'package:flutter/material.dart';
import 'package:gutgood/core/constants/app_icons.dart';
import 'package:gutgood/core/constants/app_sizes.dart';
import 'package:gutgood/core/theme/app_text_styles.dart';
import 'package:gutgood/core/theme/insight_theme.dart';
import 'package:gutgood/core/utils/responsive.dart';

class FoodImpactSectionHeader extends StatelessWidget {
  const FoodImpactSectionHeader({super.key, required this.title, required this.subtitle, this.trailing, this.icon = AppIcons.chartPie, this.iconColor = const Color(0xFF16A765)});

  final String title;
  final String subtitle;
  final Widget? trailing;
  final IconData icon;
  final Color iconColor;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Container(
        width: 40.w,
        height: 40.w,
        decoration: BoxDecoration(color: iconColor.withValues(alpha: 0.12), shape: BoxShape.circle),
        child: Icon(icon, size: 20.w, color: iconColor),
      ),
      Gap.w10,
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              softWrap: true,
              style: AppTextStyles.resolve(AppTextRole.compactLabel, display: false, weight: AppTextWeight.bold).copyWith(color: context.insightColor(const Color(0xFF0F172A))),
            ),
            if (subtitle.isNotEmpty) ...[
              Gap.h2,
              Text(subtitle, softWrap: true, style: AppTextStyles.resolve(AppTextRole.caption2, display: false).copyWith(color: context.insightColor(const Color(0xFF64748B)))),
            ],
          ],
        ),
      ),
      if (trailing != null) ...[Gap.w8, trailing!],
    ],
  );
}
