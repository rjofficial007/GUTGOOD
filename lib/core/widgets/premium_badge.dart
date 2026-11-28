import 'package:gutgood/core/constants/app_icons.dart';
import 'package:gutgood/core/constants/app_sizes.dart';
import 'package:gutgood/core/constants/app_strings.dart';
import 'package:gutgood/core/theme/app_color_scheme.dart';
import 'package:gutgood/core/theme/app_text_styles.dart';
import 'package:gutgood/core/utils/responsive.dart';
import 'package:material_ui/material_ui.dart';

class PremiumBadge extends StatelessWidget {
  const PremiumBadge({super.key});

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Premium User',
    child: Container(
      padding: EdgeInsets.symmetric(horizontal: 10.0.w, vertical: 6.0.h),
      decoration: BoxDecoration(
        color: context.appColorScheme.cardBackground,
        border: Border.all(color: context.appColorScheme.border),
        borderRadius: BorderRadius.circular(20.0.r),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Icon(AppIcons.crown, color: context.appColorScheme.textPrimary, size: 15.0.w),
          Gap.w4,
          Text(
            AppStrings.premium,
            style: AppTextStyles.captionBold.copyWith(
              color: context.appColorScheme.textPrimary,
              height: 1.0, // Removes extra line height/padding causing vertical misalignment
            ),
          ),
        ],
      ),
    ),
  );
}
