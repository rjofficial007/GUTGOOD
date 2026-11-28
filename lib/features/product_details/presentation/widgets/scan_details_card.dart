part of 'scan_result_widgets.dart';

/// Scan details presentation component.

class ScanDetailsCard extends StatelessWidget {
  const ScanDetailsCard({super.key, required this.scanData});
  final ScanResult scanData;

  @override
  Widget build(BuildContext context) {
    final t = context.bentoTheme;
    final date = DateFormat('MMM d • h:mm a').format(scanData.createdAt);
    final scanSource = (scanData.source ?? '').toLowerCase();
    final scanCategory = (scanData.category ?? '').toLowerCase();
    final isBarcodeScanRecord = scanData.isBarcodeScan && !scanSource.contains('label') && !scanCategory.contains('label') && !scanSource.contains('menu') && !scanCategory.contains('menu');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(AppIcons.fileText, color: t.textSecondary, size: 20.sp),
            Gap.w10,
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Scan details',
                    style: AppTextStyles.resolve(AppTextRole.bodySmall, weight: AppTextWeight.bold).copyWith(color: t.textPrimary, fontSize: 17.sp),
                  ),
                  Gap.h2,
                  Text(
                    'Details about this scan',
                    style: AppTextStyles.resolve(AppTextRole.caption, weight: AppTextWeight.medium).copyWith(color: t.textSecondary, fontSize: 13.sp),
                  ),
                ],
              ),
            ),
          ],
        ),
        Gap.h16,
        _detailRow(context, AppStrings.analyzedOn, date, AppIcons.calendar),
        if (!_isEstimatedTypicalServing(scanData.servingSize)) _detailRow(context, AppStrings.servingSizeRow, scanData.servingSize ?? AppStrings.standardServing, AppIcons.utensils),
        if (ScannerFeatureFlags.barcodeScanningEnabled || !isBarcodeScanRecord) _detailRow(context, AppStrings.sourceRow, scanSourceLabel(scanData), AppIcons.database),
      ],
    );
  }

  Widget _detailRow(BuildContext context, String label, String value, IconData icon) {
    final t = context.bentoTheme;
    final neutralSurface = Color.alphaBlend(t.border.withValues(alpha: 0.35), t.cardBackground);
    final neutralIconSurface = Color.alphaBlend(t.border.withValues(alpha: 0.7), t.cardBackground);
    return Container(
      margin: EdgeInsets.only(bottom: 8.h),
      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 7.h),
      decoration: BoxDecoration(color: neutralSurface, borderRadius: BorderRadius.circular(10.r)),
      child: Row(
        children: [
          Container(
            padding: EdgeInsets.all(6.w),
            decoration: BoxDecoration(color: neutralIconSurface, shape: BoxShape.circle),
            child: Icon(icon, size: 14.sp, color: t.textTertiary),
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
                    style: AppTextStyles.resolve(AppTextRole.caption, weight: AppTextWeight.medium).copyWith(color: t.textSecondary),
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
                    style: AppTextStyles.resolve(AppTextRole.caption, weight: AppTextWeight.semibold).copyWith(color: t.textPrimary),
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
