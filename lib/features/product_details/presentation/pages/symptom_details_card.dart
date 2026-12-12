part of 'symptom_detail_screen.dart';

/// Symptom details presentation component.

class _SymptomDetailsCard extends StatefulWidget {
  const _SymptomDetailsCard({required this.symptom, required this.onSymptomUpdated});

  final SymptomLog symptom;
  final ValueChanged<SymptomLog> onSymptomUpdated;

  @override
  State<_SymptomDetailsCard> createState() => _SymptomDetailsCardState();
}

class _SymptomDetailsCardState extends State<_SymptomDetailsCard> {
  bool _isLoading = false;

  Future<void> _handleTimingPrompt() async {
    if (_isLoading) return;
    if (!NetworkHelper.checkInternetOrShowSnackBar(context)) return;
    setState(() => _isLoading = true);

    try {
      var recentMeals = <MealLog>[];
      try {
        final chatHistoryNotifier = context.read<ChatHistoryNotifier>();
        recentMeals = await chatHistoryNotifier.recentConfirmedMeals();
      } catch (_) {
        // Fallback to direct service read when ChatHistoryNotifier is absent in tests
        final historyFirestoreService = sl<HistoryFirestoreService>();
        recentMeals = await historyFirestoreService.getRecentMealLogs(since: DateTime.now().subtract(const Duration(days: 2)));
      }

      if (!mounted) return;

      final choice = await showJournalEventSheet(
        context,
        title: 'When did you feel this?',
        initialTime: widget.symptom.eventTime,
        meals: recentMeals,
        initialMealId: widget.symptom.lastMealFirestoreId,
      );

      if (choice == null) return;

      final updated = widget.symptom.copyWith(occurredAt: choice.occurredAt, lastMealFirestoreId: choice.mealId, occurredAtProvenance: OccurrenceProvenance.user);

      final historyFirestoreService = sl<HistoryFirestoreService>();
      final docId = widget.symptom.firestoreId;
      final savedId = await historyFirestoreService.logSymptom(updated, docId: docId);
      final finalLog = updated.copyWith(firestoreId: docId ?? savedId);

      if (mounted) {
        try {
          unawaited(context.read<HistoryNotifier>().refreshSymptoms());
        } catch (_) {}
        widget.onSymptomUpdated(finalLog);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text(AppStrings.errorGeneral)));
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.bentoTheme;
    final visual = insightPatternVisual(widget.symptom.symptom);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final date = DateFormatter.formatFull(widget.symptom.eventTime);
    final wasConfirmedByUser = widget.symptom.occurredAtProvenance == OccurrenceProvenance.user;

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
          _SymptomSectionHeading(title: 'Log details', icon: AppIcons.info, accent: visual.accent, visual: visual),
          Gap.h12,
          _detailRow(context, 'Recorded', date, AppIcons.calendar, visual.accent),
          if (widget.symptom.source?.trim().isNotEmpty ?? false) ...[Gap.h8, _detailRow(context, 'Source', _symptomSourceLabel(widget.symptom.source!), AppIcons.messageSquare, visual.accent)],
          if (widget.symptom.duration?.trim().isNotEmpty ?? false) ...[Gap.h8, _detailRow(context, 'Duration', widget.symptom.duration!.trim(), AppIcons.clock, visual.accent)],
          Gap.h12,
          SizedBox(
            width: double.infinity,
            height: 48.h,
            child: FilledButton(
              onPressed: _isLoading ? null : _handleTimingPrompt,
              style: FilledButton.styleFrom(
                backgroundColor: t.screenBackground,
                foregroundColor: t.textPrimary,
                disabledBackgroundColor: t.screenBackground.withValues(alpha: 0.7),
                disabledForegroundColor: t.textPrimary,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14.r),
                  side: BorderSide(color: t.border.withValues(alpha: 0.55)),
                ),
                padding: EdgeInsets.symmetric(horizontal: 16.w),
              ),
              child: _isLoading
                  ? SizedBox(
                      width: 18.w,
                      height: 18.w,
                      child: CircularProgressIndicator(strokeWidth: 2, color: t.textPrimary),
                    )
                  : Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 22.w,
                          height: 22.w,
                          decoration: BoxDecoration(color: visual.accent.withValues(alpha: 0.15), shape: BoxShape.circle),
                          alignment: Alignment.center,
                          child: Icon(AppIcons.clock, size: 13.sp, color: visual.accent),
                        ),
                        Gap.w10,
                        Text(
                          wasConfirmedByUser ? 'Edit time' : 'When did you feel this?',
                          style: AppTextStyles.resolve(AppTextRole.bodySmall, weight: AppTextWeight.semibold).copyWith(color: t.textPrimary),
                        ),
                      ],
                    ),
            ),
          ),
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
              style: AppTextStyles.resolve(AppTextRole.caption, weight: AppTextWeight.medium).copyWith(color: t.textSecondary),
            ),
          ),
          Gap.w10,
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.resolve(AppTextRole.caption, weight: AppTextWeight.semibold).copyWith(color: t.textPrimary),
            ),
          ),
        ],
      ),
    );
  }
}
