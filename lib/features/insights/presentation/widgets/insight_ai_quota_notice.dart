import 'dart:async';

import 'package:gutgood/core/constants/app_icons.dart';
import 'package:gutgood/core/constants/app_sizes.dart';
import 'package:gutgood/core/constants/app_strings.dart';
import 'package:gutgood/core/theme/app_color_scheme.dart';
import 'package:gutgood/core/theme/app_text_styles.dart';
import 'package:gutgood/features/auth/presentation/pages/paywall_screen.dart';
import 'package:gutgood/features/auth/presentation/providers/auth_provider.dart';
import 'package:gutgood/features/auth/presentation/widgets/auth_bottom_sheets.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Inline state for an AI insight that could not be generated because the
/// account has reached its current free-tier allowance.
class InsightAiQuotaNotice extends StatelessWidget {
  const InsightAiQuotaNotice({super.key});

  Future<void> _openUpgrade(BuildContext context) async {
    if (context.read<GutAuthNotifier>().isAnonymous) {
      await showAuthBottomSheet(context, customMessage: 'Create an account to keep exploring personalized food insights.', onSuccess: () {});
      return;
    }
    await showPaywallScreen(context, onProceedWithLimited: () {});
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColorScheme;
    final isGuest = context.read<GutAuthNotifier>().isAnonymous;
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(AppSizes.p14),
      decoration: BoxDecoration(
        color: colors.cardBackground,
        borderRadius: BorderRadius.circular(AppSizes.r18),
        border: Border.all(color: colors.warning.withAlpha(90)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(AppIcons.alertCircle, size: 20, color: colors.warning),
          SizedBox(width: AppSizes.p10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(isGuest ? 'Free AI limit reached' : 'Daily insight limit reached', style: AppTextStyles.captionBold.copyWith(color: colors.textPrimary)),
                SizedBox(height: AppSizes.p4),
                Text(
                  isGuest ? 'Create a free account to continue getting personalized food insights.' : 'You can try insights again tomorrow, or upgrade for more personalized food recommendations.',
                  style: AppTextStyles.caption.copyWith(color: colors.textSecondary, height: 1.35),
                ),
                SizedBox(height: AppSizes.p10),
                Align(
                  alignment: Alignment.centerLeft,
                  child: SizedBox(
                    height: 34,
                    child: FilledButton(
                      onPressed: () => unawaited(_openUpgrade(context)),
                      style: FilledButton.styleFrom(
                        backgroundColor: colors.textPrimary,
                        foregroundColor: colors.cardBackground,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        shape: const RoundedSuperellipseBorder(borderRadius: BorderRadius.all(Radius.circular(10))),
                      ),
                      child: Text(isGuest ? 'Create account' : AppStrings.upgrade, style: AppTextStyles.buttonSmall.copyWith(fontSize: 13, fontWeight: FontWeight.w600)),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
