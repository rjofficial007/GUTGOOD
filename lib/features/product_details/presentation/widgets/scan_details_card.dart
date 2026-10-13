part of 'scan_result_widgets.dart';

/// Scan details presentation component.

class ScanDetailsCard extends StatelessWidget {
  const ScanDetailsCard({super.key, required this.scanData});
  final ScanResult scanData;

  @override
  Widget build(BuildContext context) {
    final t = context.bentoTheme;
    final date = DateFormat('MMM d • h:mm a').format(scanData.createdAt);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: t.positive.withAlpha(20), shape: BoxShape.circle),
              child: Icon(AppIcons.fileText, size: 22.sp, color: t.positive),
            ),
            Gap.w12,
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Scan details',
                    style: AppTextStyles.resolve(AppTextRole.subheadline, display: false, weight: AppTextWeight.semibold).copyWith(color: t.textPrimary),
                  ),
                  Text(
                    'Details about this scan.',
                    style: AppTextStyles.resolve(AppTextRole.caption, display: false, weight: AppTextWeight.regular).copyWith(color: t.textSecondary),
                  ),
                ],
              ),
            ),
          ],
        ),
        Gap.h16,
        _detailRow(context, AppStrings.analyzedOn, date, AppIcons.calendar),
        if (!_isEstimatedTypicalServing(scanData.servingSize))
          _detailRow(context, AppStrings.servingSizeRow, scanData.servingSize ?? AppStrings.standardServing, AppIcons.utensils),
        _detailRow(context, AppStrings.sourceRow, scanSourceLabel(scanData), AppIcons.database),
        _detailRow(context, AppStrings.nutritionFactsLabel, scanData.nutritionEstimated ? 'Estimated' : 'Reported', AppIcons.fileText),
      ],
    );
  }

  Widget _detailRow(BuildContext context, String label, String value, IconData icon) {
    final t = context.bentoTheme;
    return Container(
      margin: EdgeInsets.only(bottom: 8.h),
      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 7.h),
      decoration: BoxDecoration(color: t.positive.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(10.r)),
      child: Row(
        children: [
          Container(
            padding: EdgeInsets.all(6.w),
            decoration: BoxDecoration(color: t.positive.withValues(alpha: 0.16), shape: BoxShape.circle),
            child: Icon(icon, size: 14.sp, color: t.positive),
          ),
          Gap.w10,
          Expanded(
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.resolve(AppTextRole.caption, display: false, weight: AppTextWeight.medium).copyWith(color: t.textSecondary),
                  ),
                ),
                Gap.w8,
                Expanded(
                  flex: 2,
                  child: Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.end,
                    style: AppTextStyles.resolve(AppTextRole.caption, display: false, weight: AppTextWeight.semibold).copyWith(color: t.textPrimary),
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

/// 🌟 Footer: gentle nudge into chat for follow-up questions.
