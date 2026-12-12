import 'package:gutgood/core/constants/app_icons.dart';
import 'package:gutgood/core/constants/app_sizes.dart';
import 'package:gutgood/core/constants/app_strings.dart';
import 'package:gutgood/core/theme/app_color_scheme.dart';
import 'package:gutgood/core/theme/app_text_styles.dart';
import 'package:gutgood/core/utils/haptic_helper.dart';
import 'package:gutgood/core/utils/network_helper.dart';
import 'package:gutgood/core/utils/responsive.dart';
import 'package:material_ui/material_ui.dart';

/// Reusable Bento-styled Offline Error Card.
///
/// Used across details, history, and feed screens when network requests fail
/// or the device is offline. Displays a soft warning icon badge, clear heading,
/// optional subtitle, and an interactive retry button with connectivity check
/// and haptic feedback.
class GutOfflineErrorCard extends StatelessWidget {
  const GutOfflineErrorCard({super.key, required this.title, this.subtitle, required this.onRetry, this.compact = false});

  final String title;
  final String? subtitle;
  final VoidCallback onRetry;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    void handleRetry() {
      HapticHelper.light();
      if (!NetworkHelper.checkInternetOrShowSnackBar(context)) return;
      onRetry();
    }

    if (compact) {
      return Container(
        width: double.infinity,
        padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 10.h),
        decoration: BoxDecoration(
          color: colors.cardBackground,
          borderRadius: BorderRadius.circular(16.r),
          border: Border.all(color: isDark ? colors.border : colors.border.withValues(alpha: 0.6), width: 1.2),
        ),
        child: Row(
          children: [
            Container(
              width: 28.w,
              height: 28.w,
              decoration: BoxDecoration(color: colors.softWarning, shape: BoxShape.circle),
              alignment: Alignment.center,
              child: Icon(AppIcons.wifiOff, size: 14.sp, color: colors.warning),
            ),
            Gap.w10,
            Expanded(
              child: Text(
                title,
                style: context.bodySm.copyWith(fontWeight: FontWeight.w600, color: colors.textSecondary),
              ),
            ),
            TextButton.icon(
              onPressed: handleRetry,
              icon: Icon(AppIcons.refreshCw, size: 13.sp, color: colors.textPrimary),
              label: Text(AppStrings.retry, style: context.captionBold.copyWith(color: colors.textPrimary)),
            ),
          ],
        ),
      );
    }

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(18.w),
      decoration: BoxDecoration(
        color: colors.cardBackground,
        borderRadius: BorderRadius.circular(22.r),
        border: Border.all(color: isDark ? colors.border : colors.border.withValues(alpha: 0.6), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.12 : 0.04),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40.w,
                height: 40.w,
                decoration: BoxDecoration(color: colors.softWarning, shape: BoxShape.circle),
                alignment: Alignment.center,
                child: Icon(AppIcons.wifiOff, size: 20.sp, color: colors.warning),
              ),
              Gap.w12,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: context.bodyBold.copyWith(color: colors.textPrimary, fontSize: 16.sp),
                    ),
                    if (subtitle != null) ...[
                      Gap.h2,
                      Text(
                        subtitle!,
                        style: context.caption.copyWith(color: colors.textSecondary, fontSize: 13.sp, height: 1.3),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          Gap.h16,
          SizedBox(
            width: double.infinity,
            height: 44.h,
            child: OutlinedButton(
              onPressed: handleRetry,
              style: OutlinedButton.styleFrom(
                backgroundColor: isDark ? colors.cardBackground : Colors.white,
                foregroundColor: colors.textPrimary,
                side: BorderSide(color: colors.border.withValues(alpha: 0.8), width: 1.2),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14.r)),
                padding: EdgeInsets.symmetric(horizontal: 16.w),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(AppIcons.refreshCw, size: 15.sp, color: colors.textPrimary),
                  Gap.w8,
                  Text(
                    AppStrings.retry,
                    style: context.bodyBold.copyWith(fontSize: 14.sp, color: colors.textPrimary),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
