part of 'symptom_detail_screen.dart';

/// Meal context associated with the symptom log. A linked meal is presented as
/// timing context only; the UI never suggests that it caused the symptom.
class _SymptomTriggerSection extends StatefulWidget {
  const _SymptomTriggerSection({required this.symptom});

  final SymptomLog symptom;

  @override
  State<_SymptomTriggerSection> createState() => _SymptomTriggerSectionState();
}

class _SymptomTriggerSectionState extends State<_SymptomTriggerSection> {
  late final Future<String?> _mealImageFuture = _resolveMealImage();

  Future<String?> _resolveMealImage() async {
    final directImageUrl = widget.symptom.imageUrl?.trim();
    if (directImageUrl?.isNotEmpty == true) return directImageUrl;

    final mealId = widget.symptom.lastMealFirestoreId?.trim();
    if (mealId == null || mealId.isEmpty) return null;

    final meal = await sl<HistoryFirestoreService>().getMealLogById(mealId);
    final mealImageUrl = meal?.photoUrl?.trim();
    if (mealImageUrl?.isNotEmpty == true) return mealImageUrl;

    final scanId = meal?.scanId?.trim();
    if (scanId != null && scanId.isNotEmpty) {
      final scan = await sl<HistoryFirestoreService>().getScanById(scanId);
      final scanImageUrl = scan?.userImageUrl?.trim();
      if (scanImageUrl?.isNotEmpty == true) return scanImageUrl;
    }

    final chatMessageId = meal?.chatMessageId?.trim();
    if (chatMessageId == null || chatMessageId.isEmpty) return null;
    final chatMessage = await sl<ChatFirestoreService>().getMessageById(chatMessageId);
    final imageUrl = chatMessage?.imageUrls
        .where((url) => url.trim().isNotEmpty)
        .firstOrNull
        ?.trim() ??
        chatMessage?.imageUrl?.trim();
    return imageUrl?.isEmpty == true ? null : imageUrl;
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.bentoTheme;
    final visual = insightPatternVisual(widget.symptom.symptom);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final foodName = widget.symptom.foodName?.trim();
    final hasPhoto = widget.symptom.imageUrl?.trim().isNotEmpty == true;
    final title = foodName?.isNotEmpty == true
        ? foodName!
        : hasPhoto
        ? 'Meal photo'
        : 'Linked meal';
    final subtitle = foodName?.isNotEmpty == true
        ? 'Meal logged near this symptom'
        : hasPhoto
        ? 'Food photo attached to this symptom log'
        : 'Meal record linked for timing context';

    return Container(
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: theme.cardBackground,
        borderRadius: BorderRadius.circular(22.r),
        border: Border.all(
          color: isDark ? theme.border : Colors.white,
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: visual.accent.withValues(alpha: isDark ? 0.04 : 0.035),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SymptomSectionHeading(
            title: 'Meal context',
            icon: AppIcons.clock,
            accent: visual.accent,
            visual: visual,
          ),
          Gap.h14,
          Row(
            children: [
              _MealContextThumbnail(
                imageUrl: _mealImageFuture,
                accent: visual.accent,
                background: visual.background,
                asset: visual.iconAsset,
              ),
              Gap.w12,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AppTextStyles.resolve(
                        AppTextRole.body,
                        weight: AppTextWeight.semibold,
                        height: 1.3,
                      ).copyWith(color: theme.textPrimary),
                    ),
                    Gap.h3,
                    Text(
                      subtitle,
                      style: AppTextStyles.resolve(
                        AppTextRole.footnote,
                        weight: AppTextWeight.medium,
                      ).copyWith(color: theme.textSecondary),
                    ),
                  ],
                ),
              ),
            ],
          ),
          Gap.h12,
          Container(
            width: double.infinity,
            padding: EdgeInsets.symmetric(horizontal: 11.w, vertical: 9.h),
            decoration: BoxDecoration(
              color: isDark
                  ? Color.alphaBlend(visual.accent.withValues(alpha: 0.1), theme.cardBackground)
                  : visual.background,
              borderRadius: BorderRadius.circular(13.r),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(AppIcons.info, size: 14.sp, color: visual.accent),
                Gap.w8,
                Expanded(
                  child: Text(
                    'Timing can help you review your logs, but it does not confirm a cause.',
                    style: AppTextStyles.resolve(
                      AppTextRole.caption,
                      weight: AppTextWeight.medium,
                      height: 1.4,
                    ).copyWith(color: theme.textSecondary),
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

class _MealContextThumbnail extends StatelessWidget {
  const _MealContextThumbnail({
    required this.imageUrl,
    required this.accent,
    required this.background,
    required this.asset,
  });

  final Future<String?> imageUrl;
  final Color accent;
  final Color background;
  final String asset;

  @override
  Widget build(BuildContext context) {
    final theme = context.bentoTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return ClipRRect(
      borderRadius: BorderRadius.circular(15.r),
      child: SizedBox(
        width: 60.w,
        height: 60.w,
        child: FutureBuilder<String?>(
          future: imageUrl,
          builder: (context, snapshot) {
            final url = snapshot.data?.trim();
            if (url == null || url.isEmpty) {
              return Container(
                color: isDark
                    ? Color.alphaBlend(accent.withValues(alpha: 0.2), theme.cardBackground)
                    : background,
                alignment: Alignment.center,
                child: Image.asset(asset, width: 43.w, height: 43.w, fit: BoxFit.contain),
              );
            }
            return CachedNetworkImage(
              imageUrl: url,
              fit: BoxFit.cover,
              placeholder: (_, _) => Container(
                color: accent.withValues(alpha: isDark ? 0.2 : 0.1),
                alignment: Alignment.center,
                child: SizedBox(
                  width: 18.w,
                  height: 18.w,
                  child: CircularProgressIndicator(strokeWidth: 2, color: accent),
                ),
              ),
              errorWidget: (_, _, _) => Container(
                color: accent.withValues(alpha: isDark ? 0.2 : 0.1),
                alignment: Alignment.center,
                child: Image.asset(asset, width: 43.w, height: 43.w, fit: BoxFit.contain),
              ),
            );
          },
        ),
      ),
    );
  }
}
