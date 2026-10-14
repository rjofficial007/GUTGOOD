part of 'symptom_detail_screen.dart';

/// Symptom detail screen body.

class SymptomDetailScreen extends StatelessWidget {
  const SymptomDetailScreen({super.key, required this.symptom});
  final SymptomLog symptom;

  @override
  Widget build(BuildContext context) {
    final scheme = context.appColorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final hasTriggers = (symptom.foodName != null && symptom.foodName!.isNotEmpty) || (symptom.lastMealFirestoreId != null && symptom.lastMealFirestoreId!.isNotEmpty);
    final hasNotes = symptom.notes != null && symptom.notes!.trim().isNotEmpty;

    return Scaffold(
      backgroundColor: isDark ? scheme.cardBackground : const Color(0xFFFCFCFD),
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          const GutSliverAppBar(title: 'Symptom result', centerTitle: true),
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: AppSizes.p16, vertical: AppSizes.p16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 1. Symptom Identity Header (Photo + Severity Badge + Name + Tags)
                  DashboardEntrance(delay: 50, child: _SymptomHeader(symptom: symptom)),
                  Gap.h20,

                  // 2. Severity Gauge & Band Section + Expandable "Why this severity"
                  if (symptom.severity != null) ...[DashboardEntrance(delay: 100, child: _SymptomSeveritySection(symptom: symptom)), Gap.h20],

                  // 3. Quick-Signal Metric Cards Row (Severity, Mood, Sleep)
                  DashboardEntrance(delay: 150, child: _SymptomMetricsRow(symptom: symptom)),
                  Gap.h20,

                  // 4. Potential Triggers & Expert Analysis
                  if (hasTriggers) ...[DashboardEntrance(delay: 200, child: _SymptomTriggerSection(symptom: symptom)), Gap.h20],

                  // 5. Reaction Memo & User Observation
                  if (hasNotes) ...[DashboardEntrance(delay: 250, child: _SymptomNotesSection(notes: symptom.notes!)), Gap.h20],

                  // 6. Log Details (Provenance Footer)
                  DashboardEntrance(delay: 300, child: _SymptomDetailsCard(symptom: symptom)),
                  Gap.h20,

                  // 7. Footer Chat Nudge
                  const DashboardEntrance(delay: 350, child: ScanFooterCard()),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 🌟 Section 1: Symptom Identity Header (matching ScanScoreHeader).
class _SymptomHeader extends StatefulWidget {
  const _SymptomHeader({required this.symptom});
  final SymptomLog symptom;

  @override
  State<_SymptomHeader> createState() => _SymptomHeaderState();
}

class _SymptomHeaderState extends State<_SymptomHeader> {
  late final Future<String?> _imageUrlFuture = _resolveImageUrl();

  Future<String?> _resolveImageUrl() async {
    final directImageUrl = widget.symptom.imageUrl?.trim();
    if (directImageUrl != null && directImageUrl.isNotEmpty) return directImageUrl;

    final mealId = widget.symptom.lastMealFirestoreId?.trim();
    if (mealId == null || mealId.isEmpty) return null;

    final meal = await sl<HistoryFirestoreService>().getMealLogById(mealId);
    final mealImageUrl = meal?.photoUrl?.trim();
    if (mealImageUrl?.isNotEmpty == true) return mealImageUrl;

    final scanId = meal?.scanId?.trim();
    if (scanId != null && scanId.isNotEmpty) {
      final scan = await sl<HistoryFirestoreService>().getScanById(scanId);
      final uploadedScanImageUrl = scan?.userImageUrl?.trim();
      if (uploadedScanImageUrl?.isNotEmpty == true) return uploadedScanImageUrl;
    }

    final chatMessageId = meal?.chatMessageId?.trim();
    if (chatMessageId == null || chatMessageId.isEmpty) return null;
    final chatMessage = await sl<ChatFirestoreService>().getMessageById(chatMessageId);
    final uploadedImageUrl = chatMessage?.imageUrls.where((url) => url.trim().isNotEmpty).firstOrNull ?? chatMessage?.imageUrl;
    final normalizedImageUrl = uploadedImageUrl?.trim();
    return normalizedImageUrl == null || normalizedImageUrl.isEmpty ? null : normalizedImageUrl;
  }

  @override
  Widget build(BuildContext context) {
    final t = context.bentoTheme;
    final symptom = widget.symptom;
    final color = symptom.severity == null ? t.textSecondary : _severityColor(symptom.severity!);
    final size = 104.w;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: t.cardBackground,
            borderRadius: BorderRadius.circular(BentoMetrics.radius.w * 0.75),
            boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 10, offset: const Offset(0, 4))],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular((BentoMetrics.radius.w * 0.75) - 1.2),
            child: FutureBuilder<String?>(
              future: _imageUrlFuture,
              builder: (context, snapshot) {
                final imageUrl = snapshot.data;
                if (imageUrl == null || imageUrl.isEmpty) return _fallbackTile(color, size);
                return CachedNetworkImage(
                  imageUrl: imageUrl,
                  width: size,
                  height: size,
                  fit: BoxFit.cover,
                  placeholder: (_, _) => Container(
                    color: color.withValues(alpha: 0.08),
                    child: Center(
                      child: SizedBox(
                        width: 20.w,
                        height: 20.w,
                        child: CircularProgressIndicator(strokeWidth: 2, color: color),
                      ),
                    ),
                  ),
                  errorWidget: (_, _, _) => _fallbackTile(color, size),
                );
              },
            ),
          ),
        ),
        Gap.w14,
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppStrings.symptomAnalysis,
                softWrap: true,
                style: AppTextStyles.resolve(
                      AppTextRole.caption2,
                      display: false,
                      weight: AppTextWeight.semibold,
                      height: 1.3,
                    )
                    .copyWith(
                      color: t.textSecondary,
                    ),
              ),
              Gap.h6,
              Text(
                symptom.symptom,
                softWrap: true,
                style: AppTextStyles.resolve(
                      AppTextRole.title3,
                      display: true,
                      weight: AppTextWeight.semibold,
                      height: 1.2,
                      letterSpacing: 0,
                    )
                    .copyWith(
                      color: t.textPrimary,
                    ),
              ),
              Gap.h10,
              Wrap(
                spacing: 6.w,
                runSpacing: 6.h,
                children: [
                  if (symptom.severity != null) ProductDetailHeaderTag(label: 'Severity ${symptom.severity}/10', color: _severityColor(symptom.severity!)),
                  ProductDetailHeaderTag(label: DateFormatter.formatFull(symptom.eventTime), color: t.textSecondary),
                  if (symptom.foodName != null && symptom.foodName!.isNotEmpty)
                    ProductDetailHeaderTag(label: 'After ${symptom.foodName}', color: t.positive, icon: AppIcons.utensils),
                  if (symptom.source != null && symptom.source!.isNotEmpty) ProductDetailHeaderTag(label: symptom.source!, color: t.textSecondary),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Color _severityColor(int severity) {
    if (severity <= 3) return const Color(0xFF10B981);
    if (severity <= 6) return AppPalette.orange;
    return const Color(0xFFE11D48);
  }

  Widget _fallbackTile(Color color, double size) => Container(
    width: size,
    height: size,
    color: color.withValues(alpha: 0.1),
    child: Center(
      child: Icon(AppIcons.alertCircle, color: color, size: (size * 0.36).sp),
    ),
  );

}

/// 🌟 Section 2: Severity Gauge & Band Section (matching ScanScoreSection).
class _SymptomSeveritySection extends StatelessWidget {
  const _SymptomSeveritySection({required this.symptom});
  final SymptomLog symptom;

  @override
  Widget build(BuildContext context) {
    final t = context.bentoTheme;
    final severity = symptom.severity!;
    final color = _severityColor(severity);
    final bandLabel = _severityBand(severity);
    final explanation = _severityExplanation(severity, symptom);
    final factors = _getSeverityFactors(symptom);

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [color.withValues(alpha: 0.14), color.withValues(alpha: 0.05)]),
        borderRadius: BorderRadius.circular(BentoMetrics.radius.w),
        boxShadow: [BoxShadow(color: color.withValues(alpha: 0.06), blurRadius: 16, offset: const Offset(0, 4))],
      ),
      padding: EdgeInsets.all(BentoMetrics.padding.w),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              SizedBox(
                width: 96.w,
                child: ScoreGauge(score: (severity * 10).clamp(0, 100), color: color, label: 'Severity', fontSize: AppTextRole.metric26.fontSize),
              ),
              Gap.w14,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 6.w,
                      runSpacing: 4.h,
                      children: [
                        Container(
                          padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.h),
                          decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(100.r)),
                          child: Text(
                            bandLabel,
                            softWrap: true,
                            style: AppTextStyles.resolve(
                                  AppTextRole.caption2,
                                  display: false,
                                  weight: AppTextWeight.semibold,
                                  height: 1.2,
                                )
                                .copyWith(
                                  color: Colors.white,
                                ),
                          ),
                        ),
                        Text(
                          '$severity/10',
                          style: AppTextStyles.resolve(
                                AppTextRole.caption,
                                display: false,
                                weight: AppTextWeight.semibold,
                              )
                              .copyWith(
                                color: color,
                              ),
                        ),
                      ],
                    ),
                    Gap.h6,
                    Text(
                      explanation,
                      style: AppTextStyles.resolve(
                            AppTextRole.footnote,
                            display: false,
                            weight: AppTextWeight.medium,
                            height: 1.4,
                          )
                          .copyWith(
                            color: t.textPrimary,
                          ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (factors.isNotEmpty) ...[Gap.h14, _WhySeverityExpander(factors: factors, bandColor: color)],
        ],
      ),
    );
  }

  Color _severityColor(int severity) {
    if (severity <= 3) return const Color(0xFF10B981);
    if (severity <= 6) return AppPalette.orange;
    return const Color(0xFFE11D48);
  }

  String _severityBand(int severity) {
    if (severity <= 3) return 'Mild Reaction';
    if (severity <= 6) return 'Moderate Reaction';
    return 'Severe Reaction';
  }

  String _severityExplanation(int severity, SymptomLog symptom) {
    if (symptom.notes != null && symptom.notes!.isNotEmpty) {
      return symptom.notes!;
    }
    if (severity <= 3) return 'Mild discomfort reported. Keep logging to identify early sensitivity patterns.';
    if (severity <= 6) return 'Moderate reaction recorded. Consider noting nearby meals to pinpoint potential triggers.';
    return 'High severity reaction recorded. Review recent meal logs and consider consulting a gut health specialist.';
  }

  List<_SymptomFactor> _getSeverityFactors(SymptomLog symptom) {
    final factors = <_SymptomFactor>[];
    final severity = symptom.severity!;

    factors.add(
      _SymptomFactor(
        label: 'Symptom Intensity · $severity/10',
        isNegative: severity > 3,
        phrase: severity <= 3 ? 'low physical discomfort' : (severity <= 6 ? 'moderate gut distress' : 'severe gut reaction'),
      ),
    );

    if (symptom.mood != null && symptom.mood!.isNotEmpty) {
      factors.add(
        _SymptomFactor(
          label: 'Mood state · ${symptom.mood}',
          isNegative: ['anxious', 'stressed', 'sad', 'irritated', 'low'].contains(symptom.mood!.toLowerCase()),
          phrase: 'emotional state logged',
        ),
      );
    }

    if (symptom.foodName != null && symptom.foodName!.isNotEmpty) {
      factors.add(_SymptomFactor(label: 'Associated Food · ${symptom.foodName}', isNegative: true, phrase: 'potential dietary trigger under review'));
    }

    return factors;
  }
}
