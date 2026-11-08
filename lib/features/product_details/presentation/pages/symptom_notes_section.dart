part of 'symptom_detail_screen.dart';

/// Symptom notes presentation component.

class _SymptomNotesSection extends StatelessWidget {
  const _SymptomNotesSection({required this.notes, required this.visual});

  final String notes;
  final InsightPatternVisual visual;

  @override
  Widget build(BuildContext context) {
    final t = context.bentoTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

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
            title: 'Your note',
            icon: AppIcons.fileText,
            accent: visual.accent,
            visual: visual,
          ),
          Gap.h12,
          Container(
            width: double.infinity,
            padding: EdgeInsets.all(13.w),
            decoration: BoxDecoration(
              color: t.screenBackground,
              borderRadius: BorderRadius.circular(15.r),
              border: Border.all(color: t.border.withValues(alpha: isDark ? 0.9 : 0.55)),
            ),
            child: Text(
              notes,
              style: AppTextStyles.resolve(
                AppTextRole.bodySmall,
                weight: AppTextWeight.medium,
                height: 1.5,
              ).copyWith(color: t.textPrimary),
            ),
          ),
        ],
      ),
    );
  }
}

/// 🌟 Section 6: Symptom Provenance Details (matching ScanDetailsCard).
