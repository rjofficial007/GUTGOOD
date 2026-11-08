part of 'symptom_detail_screen.dart';

/// Symptom details presentation component.

class _SymptomDetailsCard extends StatelessWidget {
  const _SymptomDetailsCard({required this.symptom});
  final SymptomLog symptom;

  @override
  Widget build(BuildContext context) {
    final t = context.bentoTheme;
    final visual = insightPatternVisual(symptom.symptom);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final date = DateFormatter.formatFull(symptom.eventTime);

    return Container(
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: t.cardBackground,
        borderRadius: BorderRadius.circular(22.r),
        border: Border.all(color: isDark ? t.border : Colors.white, width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SymptomSectionHeading(
            title: 'Log details',
            icon: AppIcons.info,
            accent: visual.accent,
            visual: visual,
          ),
          Gap.h12,
          _detailRow(context, 'Recorded', date, AppIcons.calendar, visual.accent),
          if (symptom.source?.trim().isNotEmpty ?? false) ...[
            Gap.h8,
            _detailRow(context, 'Source', _symptomSourceLabel(symptom.source!), AppIcons.messageSquare, visual.accent),
          ],
          if (symptom.duration?.trim().isNotEmpty ?? false) ...[
            Gap.h8,
            _detailRow(context, 'Duration', symptom.duration!.trim(), AppIcons.clock, visual.accent),
          ],
        ],
      ),
    );
  }

  Widget _detailRow(BuildContext context, String label, String value, IconData icon, Color accent) {
    final t = context.bentoTheme;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 11.w, vertical: 10.h),
      decoration: BoxDecoration(
        color: t.screenBackground,
        borderRadius: BorderRadius.circular(13.r),
        border: Border.all(color: t.border.withValues(alpha: 0.55)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 15.sp, color: accent),
          Gap.w8,
          Expanded(
            child: Text(
              label,
              style: AppTextStyles.resolve(
                AppTextRole.caption,
                weight: AppTextWeight.medium,
              ).copyWith(color: t.textSecondary),
            ),
          ),
          Gap.w10,
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.resolve(
                AppTextRole.caption,
                weight: AppTextWeight.semibold,
              ).copyWith(color: t.textPrimary),
            ),
          ),
        ],
      ),
    );
  }
}
