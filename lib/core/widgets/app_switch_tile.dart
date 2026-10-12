import 'package:flutter/cupertino.dart' as cupertino;
import 'package:flutter/material.dart';
import 'package:gutgood/core/constants/app_sizes.dart';
import 'package:gutgood/core/theme/app_color_scheme.dart';
import 'package:gutgood/core/theme/app_text_styles.dart';

class AppSwitchTile extends StatelessWidget {
  const AppSwitchTile({
    super.key,
    this.icon,
    required this.title,
    required this.desc,
    required this.value,
    this.onChanged,
    this.showBottomBorder = true,
  });

  final IconData? icon;
  final String title;
  final String desc;
  final bool value;
  final ValueChanged<bool>? onChanged;
  final bool showBottomBorder;

  @override
  Widget build(BuildContext context) {
    final switchControl = cupertino.CupertinoSwitch(
      value: value,
      onChanged: onChanged,
      thumbColor: context.appColorScheme.cardBackground,
      activeTrackColor: context.appColorScheme.textPrimary,
      inactiveThumbColor: context.appColorScheme.textPrimary,
      inactiveTrackColor: context.appColorScheme.border,
    );

    return Container(
      padding: EdgeInsets.symmetric(vertical: AppSizes.p16),
      decoration: BoxDecoration(
        border: showBottomBorder
            ? Border(
                bottom: BorderSide(
                  color: context.appColorScheme.borderSubtle,
                ),
              )
            : null,
      ),
      child: MergeSemantics(
        child: Row(
          children: [
            if (icon != null) ...[
              Icon(
                icon,
                color: context.appColorScheme.textPrimary,
                size: AppSizes.icon20,
              ),
              SizedBox(width: AppSizes.p16),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: context.bodySm.copyWith(fontWeight: AppTextWeight.semibold.fontWeight),
                  ),
                  Text(
                    desc,
                    style: context.caption.copyWith(
                      color: context.appColorScheme.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(height: 44, child: switchControl),
          ],
        ),
      ),
    );
  }
}
