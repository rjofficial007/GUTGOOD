import 'package:gutgood/core/constants/app_icons.dart';
import 'package:gutgood/core/constants/app_sizes.dart';
import 'package:gutgood/core/constants/app_strings.dart';
import 'package:gutgood/core/models/models.dart';
import 'package:gutgood/core/theme/app_text_styles.dart';
import 'package:gutgood/core/theme/insight_bento_theme.dart';
import 'package:gutgood/core/utils/responsive.dart';
import 'package:gutgood/core/widgets/journal_event_sheet.dart';
import 'package:material_ui/material_ui.dart';

/// Card displayed on the Scan Result screen prompting the user "Did you eat this?"
/// Styled to match the Bento cards on the Scan Result screen.
class ScanConsumptionCard extends StatefulWidget {
  const ScanConsumptionCard({
    super.key,
    required this.scanData,
    required this.onConsumptionResolved,
  });

  final ScanResult scanData;
  final Future<bool> Function(bool consumed, DateTime? occurredAt) onConsumptionResolved;

  @override
  State<ScanConsumptionCard> createState() => _ScanConsumptionCardState();
}

class _ScanConsumptionCardState extends State<ScanConsumptionCard> {
  bool _isResolving = false;

  Future<void> _handleConsumed(bool consumed) async {
    if (_isResolving) return;

    DateTime? occurredAt;
    if (consumed) {
      final choice = await showJournalEventSheet(
        context,
        title: 'When did you eat this?',
      );
      if (choice == null) return;
      occurredAt = choice.occurredAt;
    }

    if (!mounted) return;
    setState(() => _isResolving = true);
    try {
      await widget.onConsumptionResolved(consumed, occurredAt);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text(AppStrings.errorGeneral)),
        );
      }
    } finally {
      if (mounted) setState(() => _isResolving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.bentoTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final iconBg = Color.alphaBlend(t.border.withValues(alpha: 0.5), t.cardBackground);

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: t.cardBackground,
        borderRadius: BorderRadius.circular(22.r),
        border: Border.all(color: isDark ? t.border : Colors.white, width: 1.5),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.08 : 0.04),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34.w,
                height: 34.w,
                decoration: BoxDecoration(
                  color: iconBg,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Icon(AppIcons.utensils, size: 17.sp, color: t.textSecondary),
              ),
              Gap.w10,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppStrings.didYouEatThis,
                      style: AppTextStyles.resolve(
                        AppTextRole.bodySmall,
                        weight: AppTextWeight.bold,
                      ).copyWith(color: t.textPrimary, fontSize: 17.sp),
                    ),
                    Gap.h2,
                    Text(
                      'Track this scan in your history and journal',
                      style: AppTextStyles.resolve(
                        AppTextRole.caption,
                        weight: AppTextWeight.medium,
                      ).copyWith(color: t.textSecondary, fontSize: 13.sp),
                    ),
                  ],
                ),
              ),
            ],
          ),
          Gap.h16,
          SizedBox(
            width: double.infinity,
            height: 48.h,
            child: FilledButton(
              onPressed: _isResolving ? null : () => _handleConsumed(true),
              style: FilledButton.styleFrom(
                backgroundColor: t.textPrimary,
                foregroundColor: t.cardBackground,
                disabledBackgroundColor: t.textPrimary.withValues(alpha: 0.7),
                disabledForegroundColor: t.cardBackground,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14.r),
                ),
                padding: EdgeInsets.symmetric(horizontal: 16.w),
              ),
              child: _isResolving
                  ? Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        SizedBox(
                          width: 18.w,
                          height: 18.w,
                          child: CircularProgressIndicator(strokeWidth: 2, color: t.cardBackground),
                        ),
                        Gap.w10,
                        Text(
                          AppStrings.loggingMeal,
                          style: AppTextStyles.resolve(
                            AppTextRole.bodySmall,
                            weight: AppTextWeight.semibold,
                          ).copyWith(color: t.cardBackground),
                        ),
                      ],
                    )
                  : Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 22.w,
                          height: 22.w,
                          decoration: BoxDecoration(color: t.cardBackground, shape: BoxShape.circle),
                          alignment: Alignment.center,
                          child: Icon(AppIcons.check, size: 13.sp, color: t.textPrimary),
                        ),
                        Gap.w10,
                        Text(
                          AppStrings.yesIAteIt,
                          style: AppTextStyles.resolve(
                            AppTextRole.bodySmall,
                            weight: AppTextWeight.semibold,
                          ).copyWith(color: t.cardBackground),
                        ),
                      ],
                    ),
            ),
          ),
          Gap.h10,
          SizedBox(
            width: double.infinity,
            height: 48.h,
            child: OutlinedButton(
              onPressed: _isResolving ? null : () => _handleConsumed(false),
              style: OutlinedButton.styleFrom(
                backgroundColor: t.screenBackground,
                foregroundColor: t.textPrimary,
                side: BorderSide(color: t.border.withValues(alpha: 0.55)),
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14.r),
                ),
                padding: EdgeInsets.symmetric(horizontal: 16.w),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 22.w,
                    height: 22.w,
                    decoration: BoxDecoration(
                      color: t.cardBackground,
                      shape: BoxShape.circle,
                      border: Border.all(color: t.border.withValues(alpha: 0.55)),
                    ),
                    alignment: Alignment.center,
                    child: Icon(AppIcons.eye, size: 13.sp, color: t.textPrimary),
                  ),
                  Gap.w10,
                  Text(
                    AppStrings.justChecking,
                    style: AppTextStyles.resolve(
                      AppTextRole.bodySmall,
                      weight: AppTextWeight.semibold,
                    ).copyWith(color: t.textPrimary),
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
