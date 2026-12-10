part of 'symptom_detail_screen.dart';

/// Symptom result detail page.
///
/// The selected symptom's shared pattern artwork and palette lead the page;
/// meal photos stay in the meal-context section so they don't read as the
/// symptom itself.
class SymptomDetailScreen extends StatefulWidget {
  const SymptomDetailScreen({super.key, required this.symptom});

  final SymptomLog symptom;

  @override
  State<SymptomDetailScreen> createState() => _SymptomDetailScreenState();
}

class _SymptomDetailScreenState extends State<SymptomDetailScreen> {
  late SymptomLog _symptom;

  @override
  void initState() {
    super.initState();
    _symptom = widget.symptom;
  }

  void _updateSymptom(SymptomLog updated) {
    setState(() {
      _symptom = updated;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.bentoTheme;
    final hasMealContext =
        (_symptom.foodName?.trim().isNotEmpty ?? false) ||
        (_symptom.lastMealFirestoreId?.trim().isNotEmpty ?? false) ||
        (_symptom.imageUrl?.trim().isNotEmpty ?? false);
    final hasNotes = _symptom.notes?.trim().isNotEmpty ?? false;
    final hasPersonalMetrics =
        _symptom.energyLevel != null ||
        (_symptom.mood?.trim().isNotEmpty ?? false) ||
        (_symptom.sleep?.trim().isNotEmpty ?? false);

    return Scaffold(
      backgroundColor: theme.screenBackground,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          GutSliverAppBar(
            title: 'Symptom result',
            centerTitle: true,
            floating: false,
            snap: false,
            pinned: true,
            backgroundColor: theme.screenBackground,
            backgroundOpacity: 1,
          ),
          SliverPadding(
            padding: EdgeInsets.fromLTRB(16.w, 16.h, 16.w, 28.h),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                _SymptomHeader(symptom: _symptom),
                if (hasPersonalMetrics) ...[
                  Gap.h14,
                  _SymptomMetricsRow(symptom: _symptom),
                ],
                if (hasMealContext) ...[
                  Gap.h14,
                  _SymptomTriggerSection(symptom: _symptom),
                ],
                if (hasNotes) ...[
                  Gap.h14,
                  _SymptomNotesSection(
                    notes: _symptom.notes!.trim(),
                    visual: insightPatternVisual(_symptom.symptom),
                  ),
                ],
                Gap.h14,
                _SymptomDetailsCard(
                  symptom: _symptom,
                  onSymptomUpdated: _updateSymptom,
                ),
              ]),
            ),
          ),
        ],
      ),
    );
  }
}

class _SymptomHeader extends StatelessWidget {
  const _SymptomHeader({required this.symptom});

  final SymptomLog symptom;

  @override
  Widget build(BuildContext context) {
    final theme = context.bentoTheme;
    final visual = insightPatternVisual(symptom.symptom);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final symptomTitle = _symptomDisplayName(symptom.symptom);
    final cardColor = _symptomTint(theme.cardBackground, visual, isDark: isDark);

    return Container(
      padding: EdgeInsets.all(18.w),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(24.r),
        border: Border.all(
          color: isDark ? theme.border : Colors.white,
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: visual.accent.withValues(alpha: isDark ? 0.08 : 0.07),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Image.asset(
                visual.iconAsset,
                width: 58.w,
                height: 58.w,
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) => Icon(
                  AppIcons.activity,
                  color: visual.accent,
                  size: 32.sp,
                ),
              ),
              Gap.w14,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'BODY SIGNAL',
                      style: AppTextStyles.resolve(
                        AppTextRole.caption,
                        weight: AppTextWeight.bold,
                        letterSpacing: 1.1,
                      ).copyWith(color: visual.accent),
                    ),
                    Gap.h4,
                    Text(
                      symptomTitle,
                      style: AppTextStyles.resolve(
                        AppTextRole.titleMedium,
                        weight: AppTextWeight.bold,
                        height: 1.15,
                      ).copyWith(color: theme.textPrimary),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (symptom.severity != null) ...[
            Gap.h14,
            Container(
              padding: EdgeInsets.all(12.w),
              decoration: BoxDecoration(
                color: _symptomIconSurface(theme.cardBackground, visual, isDark: isDark),
                borderRadius: BorderRadius.circular(16.r),
                border: Border.all(
                  color: isDark ? theme.border : Colors.white,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(AppIcons.activity, size: 16.sp, color: visual.accent),
                      Gap.w6,
                      Expanded(
                        child: Text(
                          'Reported intensity',
                          style: AppTextStyles.resolve(
                            AppTextRole.bodySmall,
                            weight: AppTextWeight.semibold,
                          ).copyWith(color: theme.textPrimary),
                        ),
                      ),
                      Text(
                        '${symptom.severity}/10',
                        style: AppTextStyles.resolve(
                          AppTextRole.bodySmall,
                          weight: AppTextWeight.bold,
                        ).copyWith(color: visual.accent),
                      ),
                    ],
                  ),
                  Gap.h8,
                  ClipRRect(
                    borderRadius: BorderRadius.circular(20.r),
                    child: LinearProgressIndicator(
                      value: (symptom.severity!.clamp(0, 10)) / 10,
                      minHeight: 6.h,
                      backgroundColor: visual.accent.withValues(alpha: 0.16),
                      valueColor: AlwaysStoppedAnimation<Color>(visual.accent),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SymptomSectionHeading extends StatelessWidget {
  const _SymptomSectionHeading({
    required this.title,
    required this.icon,
    required this.accent,
    required this.visual,
  });

  final String title;
  final IconData icon;
  final Color accent;
  final InsightPatternVisual visual;

  @override
  Widget build(BuildContext context) {
    final theme = context.bentoTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Row(
      children: [
        Container(
          width: 34.w,
          height: 34.w,
          decoration: BoxDecoration(
            color: _symptomIconSurface(theme.cardBackground, visual, isDark: isDark),
            shape: BoxShape.circle,
          ),
          alignment: Alignment.center,
          child: Icon(icon, size: 17.sp, color: accent),
        ),
        Gap.w10,
        Expanded(
          child: Text(
            title,
            style: AppTextStyles.resolve(
              AppTextRole.titleSmall,
              weight: AppTextWeight.bold,
            ).copyWith(color: theme.textPrimary),
          ),
        ),
      ],
    );
  }
}

Color _symptomTint(Color surface, InsightPatternVisual visual, {required bool isDark}) {
  if (!isDark) return visual.background;
  return Color.alphaBlend(visual.accent.withValues(alpha: 0.14), surface);
}

Color _symptomIconSurface(Color surface, InsightPatternVisual visual, {required bool isDark}) {
  if (!isDark) return visual.background;
  return Color.alphaBlend(visual.accent.withValues(alpha: 0.22), surface);
}

String _symptomDisplayName(String value) {
  final trimmed = value.trim();
  if (trimmed.isEmpty) return 'Symptom';
  return '${trimmed[0].toUpperCase()}${trimmed.substring(1)}';
}

String _symptomSourceLabel(String value) {
  final source = value.trim();
  if (source.toLowerCase() == 'chat') return 'Logged in chat';
  if (source.toLowerCase() == 'manual') return 'Logged manually';
  if (source.isEmpty) return '';
  return '${source[0].toUpperCase()}${source.substring(1)}';
}
