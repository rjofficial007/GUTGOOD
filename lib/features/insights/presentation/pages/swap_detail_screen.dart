import 'dart:async';
import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/services.dart';
import 'package:gutgood/core/ai/client/ai_exceptions.dart';
import 'package:gutgood/core/constants/app_icons.dart';
import 'package:gutgood/core/constants/app_sizes.dart';
import 'package:gutgood/core/constants/app_strings.dart';
import 'package:gutgood/core/di/di_instance.dart';
import 'package:gutgood/core/models/models.dart';
import 'package:gutgood/core/theme/app_color_scheme.dart';
import 'package:gutgood/core/theme/app_text_styles.dart';
import 'package:gutgood/core/theme/insight_theme.dart';
import 'package:gutgood/core/utils/haptic_helper.dart';
import 'package:gutgood/core/utils/image_utils.dart';
import 'package:gutgood/core/utils/logger_service.dart';
import 'package:gutgood/core/utils/network_error_classifier.dart';
import 'package:gutgood/core/utils/network_helper.dart';
import 'package:gutgood/core/utils/responsive.dart';
import 'package:gutgood/features/insights/application/usecases/generate_swap_detail_usecase.dart';
import 'package:gutgood/features/insights/presentation/widgets/insight_ai_quota_notice.dart';
import 'package:gutgood/features/insights/presentation/widgets/insight_feed/insight_ui_kit.dart';
import 'package:gutgood/features/profile/presentation/providers/profile_provider.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shimmer/shimmer.dart';

// General reference amounts used for the ring arcs; these are not personal
// nutrition targets.
const _proteinDailyReference = 50.0;
const _fatDailyReference = 78.0;
const _carbohydrateDailyReference = 275.0;
const _calorieDailyReference = 2000.0;
const _proteinBenefitAccent = Color(0xFFF04452);
const _grainBenefitAccent = Color(0xFFFFB800);
const _plantBenefitAccent = Color(0xFF16A34A);
const _balancedFoodAccent = Color(0xFFF07822);

/// Swap Details screen matching the exact UI/UX mockup.
class SwapDetailScreen extends StatefulWidget {
  const SwapDetailScreen({super.key, required this.alternative, this.sourceFoodName = ''});

  final SwapAlternative alternative;
  final String sourceFoodName;

  @override
  State<SwapDetailScreen> createState() => _SwapDetailScreenState();
}

class _SwapDetailScreenState extends State<SwapDetailScreen> {
  bool _isLoadingSwapDetails = true;
  bool _swapDetailsGenerationFailed = false;
  bool _swapDetailsQuotaExceeded = false;
  SwapDetailEnrichment? _swapDetails;
  int _detailRequestGeneration = 0;

  @override
  void initState() {
    super.initState();
    AppLogger.data('SwapDetailScreen', {'sourceFoodName': widget.sourceFoodName, 'alternative': widget.alternative.toMap()});
    // Capture personalization once. A later profile stream update must not
    // restart an already-running AI request; the user can retry explicitly.
    final profile = _currentProfile();
    unawaited(_loadSwapDetails(profile: profile));
  }

  @override
  void didUpdateWidget(covariant SwapDetailScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.alternative.foodId != widget.alternative.foodId || oldWidget.alternative.name != widget.alternative.name || oldWidget.sourceFoodName != widget.sourceFoodName) {
      _swapDetails = null;
      _isLoadingSwapDetails = true;
      _swapDetailsGenerationFailed = false;
      _swapDetailsQuotaExceeded = false;
      final profile = _currentProfile();
      unawaited(_loadSwapDetails(profile: profile));
    }
  }

  UserProfile? _currentProfile() => Provider.of<ProfileNotifier?>(context, listen: false)?.profile;

  Future<void> _loadSwapDetails({UserProfile? profile}) async {
    final requestGeneration = ++_detailRequestGeneration;
    final alternative = widget.alternative;
    final sourceFoodName = widget.sourceFoodName;
    try {
      final details = await sl<GenerateSwapDetailUseCase>().execute(alternative: alternative, sourceFoodName: sourceFoodName, profile: profile);
      if (!mounted ||
          requestGeneration != _detailRequestGeneration ||
          widget.alternative.foodId != alternative.foodId ||
          widget.alternative.name != alternative.name ||
          widget.sourceFoodName != sourceFoodName) {
        return;
      }
      setState(() {
        _swapDetails = details;
        _swapDetailsGenerationFailed = details == null;
        _swapDetailsQuotaExceeded = false;
      });
    } catch (error, stackTrace) {
      if (error is AiQuotaExceededException) {
        AppLogger.ai('Swap detail generation quota exceeded for ${alternative.name}');
      } else if (error is AiNetworkException || isOfflineError(error)) {
        AppLogger.network('Swap detail generation offline for ${alternative.name}');
      } else {
        AppLogger.ai('Could not generate swap detail information for ${alternative.name}', error: error, stackTrace: stackTrace);
      }
      if (mounted && requestGeneration == _detailRequestGeneration && widget.alternative.name == alternative.name && widget.sourceFoodName == sourceFoodName) {
        setState(() {
          _swapDetailsGenerationFailed = error is! AiQuotaExceededException;
          _swapDetailsQuotaExceeded = error is AiQuotaExceededException;
        });
      }
    } finally {
      if (mounted && requestGeneration == _detailRequestGeneration && widget.alternative.name == alternative.name && widget.sourceFoodName == sourceFoodName) {
        setState(() => _isLoadingSwapDetails = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final alternative = widget.alternative;
    final sourceFoodName = widget.sourceFoodName;
    final theme = context.insightTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final benefits = _swapDetails?.benefits ?? alternative.benefits;
    // Swap-generation payloads are card-only. Nutrition belongs to the
    // cached detail enrichment generated when this screen is opened.
    final nutrition = _swapDetails?.nutrition ?? alternative.nutrition;
    final mainNutrition = <(String, String, Color, double)>[
      if (nutrition.protein?.trim().isNotEmpty == true) ('Protein', nutrition.protein!, const Color(0xFF3DC369), _proteinDailyReference),
      if (nutrition.totalFat?.trim().isNotEmpty == true) ('Fat', nutrition.totalFat!, const Color(0xFFFFCD0E), _fatDailyReference),
      if (nutrition.carbohydrates?.trim().isNotEmpty == true) ('Carbs', nutrition.carbohydrates!, const Color(0xFFD0C1AF), _carbohydrateDailyReference),
      if (nutrition.calories != null) ('Calories', nutrition.calories.toString(), const Color(0xFF9A98A5), _calorieDailyReference),
    ];

    final heroDescription = alternative.whyBetterOption?.trim().isNotEmpty == true
        ? alternative.whyBetterOption!.trim()
        : alternative.reason?.trim().isNotEmpty == true
        ? alternative.reason!.trim()
        : sourceFoodName.trim().isNotEmpty
        ? 'A suggested swap for $sourceFoodName.'
        : '';

    final scaffoldBg = theme.scaffold;

    return Scaffold(
      backgroundColor: scaffoldBg,
      body: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light.copyWith(statusBarColor: Colors.transparent),
        child: Stack(
          children: [
            StretchingOverscrollIndicator(
              axisDirection: AxisDirection.down,
              child: CustomScrollView(
                // Clamping physics keeps the viewport anchored at either edge;
                // the overscroll indicator stretches the content instead of
                // exposing a blank gap when pulled past the top or bottom.
                physics: const ClampingScrollPhysics(),
                slivers: [
                  SliverToBoxAdapter(
                    child: _SwapHeroHeader(alternative: alternative, description: heroDescription),
                  ),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(18.w, 8.h, 18.w, MediaQuery.paddingOf(context).bottom + 18.h),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (mainNutrition.isNotEmpty) ...[
                            _SwapMacroRow(items: mainNutrition),
                            if (nutrition.basis?.trim().isNotEmpty == true) ...[Gap.h4, Text(nutrition.basis!.trim(), style: context.caption.copyWith(color: theme.textSecondary))],
                            Gap.h12,
                          ] else if (_isLoadingSwapDetails) ...[
                            _SwapMacroRow.shimmer(isDark: isDark),
                            Gap.h12,
                          ],

                          if (_swapDetailsQuotaExceeded) ...[const InsightAiQuotaNotice(), Gap.h12],

                          if (!_swapDetailsQuotaExceeded && benefits.isNotEmpty) ...[
                            _SwapBenefitsSection(benefits: benefits, isDark: isDark),
                            Gap.h12,
                          ] else if (!_swapDetailsQuotaExceeded && _isLoadingSwapDetails) ...[
                            _SwapBenefitsSection.shimmer(isDark: isDark),
                            Gap.h12,
                          ] else if (!_swapDetailsQuotaExceeded && _swapDetailsGenerationFailed) ...[
                            _SwapDetailsRetryCard(
                              onRetry: () {
                                if (!NetworkHelper.checkInternetOrShowSnackBar(context)) return;
                                setState(() {
                                  _isLoadingSwapDetails = true;
                                  _swapDetailsGenerationFailed = false;
                                  _swapDetailsQuotaExceeded = false;
                                });
                                unawaited(_loadSwapDetails(profile: _currentProfile()));
                              },
                            ),
                            Gap.h12,
                          ],

                          if (_swapDetails?.ingredients.isNotEmpty == true) ...[
                            _SwapIngredientsSection(ingredients: _swapDetails!.ingredients),
                            Gap.h12,
                          ] else if (_isLoadingSwapDetails) ...[
                            _SwapIngredientsSection.shimmer(isDark: isDark),
                            Gap.h12,
                          ],

                          if (_swapDetails?.hasGutGoodTip == true) ...[
                            _GutGoodTipCard(text: _swapDetails!.gutGoodTip, isDark: isDark),
                          ] else if (_isLoadingSwapDetails) ...[
                            _GutGoodTipCard.shimmer(isDark: isDark),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Positioned(
              left: 18.w,
              top: MediaQuery.paddingOf(context).top + 10.h,
              child: Semantics(
                label: 'Go back',
                button: true,
                child: _SwapHeroCircleButton(icon: AppIcons.arrowLeftBold, label: 'Back', onPressed: () => Navigator.of(context).maybePop()),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SwapHeroHeader extends StatelessWidget {
  const _SwapHeroHeader({required this.alternative, required this.description});

  final SwapAlternative alternative;
  final String description;

  @override
  Widget build(BuildContext context) {
    final theme = context.insightTheme;
    final heroHeight = 390.h;
    final labelStyle = AppTextStyles.resolve(AppTextRole.caption, weight: AppTextWeight.bold).copyWith(color: const Color(0xFF111111));
    final titleStyle = AppTextStyles.resolve(AppTextRole.titleLarge, weight: AppTextWeight.heavy).copyWith(color: theme.textPrimary);
    final descriptionStyle = AppTextStyles.resolve(AppTextRole.body, weight: AppTextWeight.semibold, height: 1.4).copyWith(color: theme.textSecondary);
    final textWidth = math.max(0.0, MediaQuery.sizeOf(context).width - 88.w).toDouble();
    final textScaler = MediaQuery.textScalerOf(context);

    double measureTextHeight(String text, TextStyle style) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: Directionality.of(context),
        textScaler: textScaler,
      )..layout(maxWidth: textWidth);
      final height = painter.height;
      painter.dispose();
      return height;
    }

    final labelHeight = measureTextHeight('Try this instead', labelStyle) + 10.h;
    final titleHeight = measureTextHeight(alternative.name, titleStyle);
    final descriptionHeight = description.trim().isEmpty ? 0.0 : measureTextHeight(description, descriptionStyle) + 4.h;
    final contentHeight = labelHeight + 8.h + titleHeight + descriptionHeight;
    final fadeStart = (heroHeight - contentHeight).clamp(0.0, heroHeight).toDouble();
    final imageHeight = math.min(fadeStart + 64.h, heroHeight - 24.h).toDouble();
    final fadeStartStop = (fadeStart / imageHeight).clamp(0.0, 1.0).toDouble();
    return SizedBox(
      // Keep enough hero height for the badge, wrapped title, and description.
      // The text is positioned at the bottom of this area, so the former
      // negative offset let longer titles overflow into the next sliver.
      height: heroHeight,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: imageHeight,
            child: ShaderMask(
              blendMode: BlendMode.dstIn,
              shaderCallback: (bounds) => LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: [0, fadeStartStop, 1],
                colors: const [Colors.white, Colors.white, Colors.transparent],
              ).createShader(bounds),
              child: InsightUiKit.foodImage(
                resolveFoodImageKeyword(name: alternative.name, imageKeyword: alternative.imageKeyword),
                // Resolve a high-resolution source and crop it into a wide,
                // full-width hero banner.
                imageUrl: null,
                fit: BoxFit.cover,
                alignment: Alignment.topCenter,
                filterQuality: FilterQuality.high,
                fallbackWidth: 1800,
                fallbackHeight: 1700,
                preferHighResolution: true,
                placeholder: ColoredBox(color: theme.cardSubtle),
                errorWidget: ColoredBox(color: theme.cardSubtle),
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: 150.h,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.black.withValues(alpha: 0.22), Colors.transparent]),
              ),
            ),
          ),
          Positioned(
            left: 24.w,
            right: 64.w,
            bottom: 0,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 5.h),
                  decoration: BoxDecoration(color: const Color(0xFFCAF659), borderRadius: BorderRadius.circular(100.w)),
                  child: Text(AppStrings.tryThisInstead, style: labelStyle),
                ),
                Gap.h8,
                Text(alternative.name, style: titleStyle),
                if (description.trim().isNotEmpty) ...[Gap.h4, Text(description, style: descriptionStyle)],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SwapHeroCircleButton extends StatelessWidget {
  const _SwapHeroCircleButton({required this.icon, required this.label, required this.onPressed});

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = context.insightTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: isDark ? theme.card.withValues(alpha: 0.96) : Colors.white.withValues(alpha: 0.96),
      shape: CircleBorder(side: BorderSide(color: isDark ? theme.border : Colors.white.withValues(alpha: 0.72))),
      elevation: 3,
      shadowColor: const Color(0x33000000),
      child: IconButton(
        onPressed: onPressed,
        tooltip: label,
        constraints: BoxConstraints.tightFor(width: 46.w, height: 46.w),
        padding: EdgeInsets.zero,
        icon: Icon(icon, size: 21.w, color: theme.textPrimary),
      ),
    );
  }
}

class _SwapMacroRow extends StatelessWidget {
  const _SwapMacroRow({required this.items}) : _isShimmer = false, _isDark = false;

  const _SwapMacroRow.shimmer({required bool isDark}) : items = const [], _isShimmer = true, _isDark = isDark;

  final List<(String, String, Color, double)> items;
  final bool _isShimmer;
  final bool _isDark;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (var index = 0; index < (_isShimmer ? 4 : items.length); index++) ...[
        if (index > 0) Gap.w6,
        Expanded(
          child: _isShimmer ? _SwapMacroCardShimmer(isDark: _isDark) : _SwapMacroCard(label: items[index].$1, value: items[index].$2, accent: items[index].$3, dailyReference: items[index].$4),
        ),
      ],
    ],
  );
}

class _SwapMacroCardShimmer extends StatelessWidget {
  const _SwapMacroCardShimmer({required this.isDark});

  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final theme = context.insightTheme;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 4.w, vertical: 6.h),
      decoration: BoxDecoration(
        color: theme.card,
        borderRadius: BorderRadius.circular(20.w),
        border: Border.all(color: isDark ? theme.border : Colors.white, width: 1.w),
        boxShadow: isDark ? const [] : [BoxShadow(color: Colors.black.withValues(alpha: 0.035), blurRadius: 14.w, offset: Offset(0, 4.w))],
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final diameter = math.min(72.w, constraints.maxWidth);
          final baseColor = isDark ? const Color(0xFF34353D) : const Color(0xFFE8E6EC);
          final highlightColor = isDark ? const Color(0xFF50515A) : const Color(0xFFFCFBFE);
          return Center(
            child: SizedBox.square(
              dimension: diameter,
              child: Shimmer.fromColors(
                baseColor: baseColor,
                highlightColor: highlightColor,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Padding(
                      padding: EdgeInsets.all(3.w),
                      child: SizedBox.expand(
                        child: CircularProgressIndicator(value: 0.78, strokeWidth: 4.w, strokeCap: StrokeCap.round, backgroundColor: baseColor, color: highlightColor),
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _SwapDetailSkeletonBlock(width: 29.w, height: 10.w),
                        SizedBox(height: 4.h),
                        _SwapDetailSkeletonBlock(width: 36.w, height: 7.w),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _SwapMacroCard extends StatelessWidget {
  const _SwapMacroCard({required this.label, required this.value, required this.accent, required this.dailyReference});

  final String label;
  final String value;
  final Color accent;
  final double dailyReference;

  @override
  Widget build(BuildContext context) {
    final theme = context.insightTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final progress = (_parseNutritionAmount(value) / dailyReference).clamp(0.0, 1.0).toDouble();
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 4.w, vertical: 6.h),
      decoration: BoxDecoration(
        color: theme.card,
        borderRadius: BorderRadius.circular(20.w),
        border: Border.all(color: isDark ? theme.border : Colors.white, width: 1.w),
        boxShadow: isDark ? const [] : [BoxShadow(color: Colors.black.withValues(alpha: 0.035), blurRadius: 14.w, offset: Offset(0, 4.w))],
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final diameter = math.min(72.w, constraints.maxWidth);
          return Center(
            child: SizedBox.square(
              dimension: diameter,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  SizedBox.expand(
                    child: CircularProgressIndicator(
                      value: progress,
                      strokeWidth: 4.w,
                      strokeCap: StrokeCap.round,
                      backgroundColor: isDark ? Color.alphaBlend(accent.withValues(alpha: 0.2), theme.card) : accent.withValues(alpha: 0.12),
                      color: accent,
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: 4.w),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            value,
                            style: AppTextStyles.resolve(AppTextRole.body, weight: AppTextWeight.heavy).copyWith(color: theme.textPrimary),
                          ),
                        ),
                        SizedBox(height: 1.h),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            label,
                            style: AppTextStyles.resolve(AppTextRole.caption, weight: AppTextWeight.semibold).copyWith(color: theme.textSecondary),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _SwapIngredientsSection extends StatelessWidget {
  const _SwapIngredientsSection({required this.ingredients}) : _isShimmer = false, _isDark = false;

  const _SwapIngredientsSection.shimmer({required bool isDark}) : ingredients = const [], _isShimmer = true, _isDark = isDark;

  final List<SwapIngredient> ingredients;
  final bool _isShimmer;
  final bool _isDark;

  @override
  Widget build(BuildContext context) {
    final theme = context.insightTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(14.w, 14.h, 14.w, 12.h),
      decoration: BoxDecoration(
        color: theme.card,
        borderRadius: BorderRadius.circular(22.w),
        border: Border.all(color: isDark ? theme.border : Colors.white, width: 1.w),
        boxShadow: isDark ? const [] : [BoxShadow(color: Colors.black.withValues(alpha: 0.035), blurRadius: 14.w, offset: Offset(0, 4.w))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Ingredients',
            style: AppTextStyles.resolve(AppTextRole.titleSmall, weight: AppTextWeight.bold).copyWith(color: theme.textPrimary),
          ),
          Gap.h10,
          if (_isShimmer)
            _SwapIngredientRowShimmer(isDark: _isDark)
          else
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var index = 0; index < ingredients.length; index++) ...[
                    if (index > 0) Gap.w6,
                    SizedBox(
                      width: 60.w,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(12.w),
                            child: SizedBox(
                              width: 60.w,
                              height: 58.h,
                              child: Builder(
                                builder: (context) {
                                  final name = ingredients[index].name;
                                  final mealDbUrl = getTheMealDbIngredientImageUrl(name, isSmall: true);
                                  final fallbackKeyword = ingredients[index].imageKeyword?.trim().isNotEmpty == true ? ingredients[index].imageKeyword!.trim() : ingredients[index].name;

                                  if (mealDbUrl != null) {
                                    return Container(
                                      color: theme.cardSubtle,
                                      child: CachedNetworkImage(
                                        imageUrl: mealDbUrl,
                                        width: 60.w,
                                        height: 58.h,
                                        fit: BoxFit.cover,
                                        placeholder: (_, _) => ColoredBox(color: theme.cardSubtle),
                                        errorWidget: (_, _, _) => InsightUiKit.foodImage(
                                          fallbackKeyword,
                                          isIngredient: true,
                                          fit: BoxFit.cover,
                                          placeholder: ColoredBox(color: theme.cardSubtle),
                                          errorWidget: ColoredBox(color: theme.cardSubtle),
                                        ),
                                      ),
                                    );
                                  }

                                  return InsightUiKit.foodImage(
                                    fallbackKeyword,
                                    isIngredient: true,
                                    fit: BoxFit.cover,
                                    placeholder: ColoredBox(color: theme.cardSubtle),
                                    errorWidget: ColoredBox(color: theme.cardSubtle),
                                  );
                                },
                              ),
                            ),
                          ),
                          Gap.h4,
                          Text(
                            ingredients[index].name,
                            style: AppTextStyles.resolve(AppTextRole.caption, weight: AppTextWeight.bold).copyWith(color: theme.textPrimary),
                          ),
                          if (ingredients[index].description.isNotEmpty) ...[
                            Gap.h2,
                            Text(
                              ingredients[index].description,
                              style: AppTextStyles.resolve(AppTextRole.caption, weight: AppTextWeight.semibold).copyWith(color: theme.textSecondary),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _SwapIngredientRowShimmer extends StatelessWidget {
  const _SwapIngredientRowShimmer({required this.isDark});

  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final baseColor = isDark ? const Color(0xFF34353D) : const Color(0xFFE8E6EC);
    final highlightColor = isDark ? const Color(0xFF50515A) : const Color(0xFFFCFBFE);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      child: Shimmer.fromColors(
        baseColor: baseColor,
        highlightColor: highlightColor,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var index = 0; index < 5; index++) ...[
              if (index > 0) Gap.w6,
              SizedBox(
                width: 60.w,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12.w),
                      child: _SwapDetailSkeletonBlock(width: 60.w, height: 58.h, radius: 12.w),
                    ),
                    Gap.h4,
                    _SwapDetailSkeletonBlock(width: 44.w, height: 8.w),
                    Gap.h2,
                    _SwapDetailSkeletonBlock(width: 35.w, height: 8.w),
                    Gap.h4,
                    _SwapDetailSkeletonBlock(width: 54.w, height: 7.w),
                    Gap.h3,
                    _SwapDetailSkeletonBlock(width: 38.w, height: 7.w),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SwapDetailSkeletonBlock extends StatelessWidget {
  const _SwapDetailSkeletonBlock({required this.width, required this.height, this.radius = 100});

  final double width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    height: height,
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(radius)),
  );
}

class _SwapDetailsRetryCard extends StatelessWidget {
  const _SwapDetailsRetryCard({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = context.insightTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: theme.card,
        borderRadius: BorderRadius.circular(22.r),
        border: Border.all(color: isDark ? theme.border : theme.border.withValues(alpha: 0.6), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.12 : 0.04),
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
                width: 36.w,
                height: 36.w,
                decoration: BoxDecoration(color: context.appColorScheme.softWarning, shape: BoxShape.circle),
                alignment: Alignment.center,
                child: Icon(AppIcons.wifiOff, size: 18.sp, color: context.appColorScheme.warning),
              ),
              Gap.w12,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'AI Swap Details Offline',
                      style: AppTextStyles.resolve(AppTextRole.bodySmall, weight: AppTextWeight.bold).copyWith(color: theme.textPrimary, fontSize: 15.sp),
                    ),
                    Gap.h2,
                    Text(
                      'Connect to the internet to load detailed benefits, ingredients, and gut health tips.',
                      style: AppTextStyles.resolve(AppTextRole.caption, weight: AppTextWeight.medium).copyWith(color: theme.textSecondary, fontSize: 13.sp, height: 1.3),
                    ),
                  ],
                ),
              ),
            ],
          ),
          Gap.h14,
          SizedBox(
            width: double.infinity,
            height: 42.h,
            child: OutlinedButton(
              onPressed: () {
                HapticHelper.light();
                onRetry();
              },
              style: OutlinedButton.styleFrom(
                backgroundColor: isDark ? theme.card : Colors.white,
                foregroundColor: theme.textPrimary,
                side: BorderSide(color: theme.border.withValues(alpha: 0.8), width: 1.2),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14.r)),
                padding: EdgeInsets.symmetric(horizontal: 16.w),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(AppIcons.refreshCw, size: 15.sp, color: theme.textPrimary),
                  Gap.w8,
                  Text(
                    AppStrings.retry,
                    style: AppTextStyles.resolve(AppTextRole.bodySmall, weight: AppTextWeight.semibold).copyWith(color: theme.textPrimary),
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

double _parseNutritionAmount(String value) {
  final match = RegExp(r'-?\d+(?:\.\d+)?').firstMatch(value);
  return match == null ? 0 : (double.tryParse(match.group(0)!) ?? 0);
}

class _SwapBenefitsSection extends StatelessWidget {
  const _SwapBenefitsSection({required this.benefits, required this.isDark}) : _isShimmer = false;

  const _SwapBenefitsSection.shimmer({required this.isDark}) : benefits = const [], _isShimmer = true;

  final List<SwapBenefit> benefits;
  final bool isDark;
  final bool _isShimmer;

  @override
  Widget build(BuildContext context) {
    final theme = context.insightTheme;
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: isDark ? theme.cardSubtle : const Color(0xFFF8F7FC),
        borderRadius: BorderRadius.circular(24.w),
        border: Border.all(color: isDark ? theme.border : Colors.white, width: 1.w),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Why it’s a good choice',
            style: AppTextStyles.resolve(AppTextRole.titleSmall, weight: AppTextWeight.bold).copyWith(color: theme.textPrimary),
          ),
          Gap.h10,
          if (_isShimmer)
            for (var index = 0; index < 3; index++) ...[if (index > 0) Gap.h8, _SwapBenefitRowShimmer(isDark: isDark)]
          else
            for (var index = 0; index < benefits.length; index++) ...[if (index > 0) Gap.h8, _SwapBenefitRow(benefit: benefits[index], isDark: isDark)],
        ],
      ),
    );
  }
}

class _SwapBenefitRowShimmer extends StatelessWidget {
  const _SwapBenefitRowShimmer({required this.isDark});

  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final baseColor = isDark ? const Color(0xFF34353D) : const Color(0xFFE8E6EC);
    final highlightColor = isDark ? const Color(0xFF50515A) : const Color(0xFFFCFBFE);
    return Shimmer.fromColors(
      baseColor: baseColor,
      highlightColor: highlightColor,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40.w,
            height: 40.w,
            decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
          ),
          Gap.w12,
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(top: 2.h),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _SwapDetailSkeletonBlock(width: 126.w, height: 11.w),
                  Gap.h6,
                  _SwapDetailSkeletonBlock(width: double.infinity, height: 9.w),
                  Gap.h4,
                  FractionallySizedBox(
                    widthFactor: 0.74,
                    alignment: AlignmentDirectional.centerStart,
                    child: _SwapDetailSkeletonBlock(width: double.infinity, height: 9.w),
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

class _SwapBenefitRow extends StatelessWidget {
  const _SwapBenefitRow({required this.benefit, required this.isDark});

  final SwapBenefit benefit;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final theme = context.insightTheme;
    final visual = _benefitVisual(benefit, theme, isDark);
    final icon = visual.$1;
    final accent = visual.$2;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 40.w,
          height: 40.w,
          decoration: BoxDecoration(color: _benefitIconBackground(accent, theme, isDark), shape: BoxShape.circle),
          alignment: Alignment.center,
          child: Icon(icon, size: 21.w, color: accent),
        ),
        Gap.w12,
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                benefit.title,
                style: AppTextStyles.resolve(AppTextRole.body, weight: AppTextWeight.bold).copyWith(color: theme.textPrimary),
              ),
              if (benefit.description.trim().isNotEmpty) ...[
                Gap.h2,
                Text(
                  benefit.description,
                  style: AppTextStyles.resolve(AppTextRole.footnote, weight: AppTextWeight.semibold).copyWith(color: theme.textSecondary),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

Color _benefitIconBackground(Color accent, InsightTheme theme, bool isDark) {
  if (accent == theme.error || accent == _proteinBenefitAccent) {
    return isDark ? const Color(0xFF452A31) : const Color(0xFFFFE1E6);
  }
  if (accent == theme.warning || accent == _grainBenefitAccent) {
    return isDark ? const Color(0xFF493B20) : const Color(0xFFFFF0B8);
  }
  if (accent == theme.success || accent == _plantBenefitAccent) {
    return isDark ? const Color(0xFF20392D) : const Color(0xFFDDF5E7);
  }
  if (accent == _balancedFoodAccent) {
    return isDark ? const Color(0xFF493222) : const Color(0xFFFFE5D2);
  }
  if (accent == theme.purple) return isDark ? const Color(0xFF342B50) : const Color(0xFFEDE8FF);
  return isDark ? const Color(0xFF30313A) : const Color(0xFFE9EAF0);
}

class _GutGoodTipCard extends StatelessWidget {
  const _GutGoodTipCard({required this.text, required this.isDark}) : _isShimmer = false;

  const _GutGoodTipCard.shimmer({required this.isDark}) : text = null, _isShimmer = true;

  final String? text;
  final bool isDark;
  final bool _isShimmer;

  @override
  Widget build(BuildContext context) {
    final theme = context.insightTheme;
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF17251D) : const Color(0xFFF0F9F4),
        borderRadius: BorderRadius.circular(22.w),
        border: Border.all(color: isDark ? theme.border : Colors.white, width: 1.w),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 42.w,
            height: 42.w,
            decoration: BoxDecoration(color: isDark ? const Color(0xFF1F3A27) : const Color(0xFFE4F7E3), shape: BoxShape.circle),
            alignment: Alignment.center,
            child: Icon(AppIcons.lightbulbFill, size: 22.w, color: const Color(0xFF11B226)),
          ),
          Gap.w12,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'GutGood tip',
                  style: AppTextStyles.resolve(AppTextRole.body, weight: AppTextWeight.bold).copyWith(color: theme.textPrimary),
                ),
                Gap.h3,
                if (_isShimmer)
                  ExcludeSemantics(
                    child: Shimmer.fromColors(
                      baseColor: isDark ? const Color(0xFF344239) : const Color(0xFFDCE9DE),
                      highlightColor: isDark ? const Color(0xFF53645A) : const Color(0xFFFAFFFB),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          FractionallySizedBox(
                            widthFactor: 0.94,
                            alignment: AlignmentDirectional.centerStart,
                            child: _TipShimmerLine(height: 12.w),
                          ),
                          Gap.h6,
                          FractionallySizedBox(
                            widthFactor: 0.68,
                            alignment: AlignmentDirectional.centerStart,
                            child: _TipShimmerLine(height: 12.w),
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  Text(
                    text ?? '',
                    style: AppTextStyles.resolve(AppTextRole.bodySmall, weight: AppTextWeight.semibold, height: 1.4).copyWith(color: theme.textSecondary),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TipShimmerLine extends StatelessWidget {
  const _TipShimmerLine({required this.height});

  final double height;

  @override
  Widget build(BuildContext context) => Container(
    height: height,
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(height / 2)),
  );
}

(IconData, Color) _benefitVisual(SwapBenefit benefit, InsightTheme theme, bool isDark) {
  final copy = '${benefit.title} ${benefit.description}'.toLowerCase();
  if (copy.contains('protein') || copy.contains('fullness') || copy.contains('muscle')) {
    return (AppIcons.heartFill, isDark ? theme.error : _proteinBenefitAccent);
  }
  if (copy.contains('fiber') || copy.contains('grain') || copy.contains('carb')) {
    return (AppIcons.grainsFill, isDark ? theme.warning : _grainBenefitAccent);
  }
  if (copy.contains('flavor') || copy.contains('balanced')) {
    return (AppIcons.bowlFoodFill, _balancedFoodAccent);
  }
  if (copy.contains('fat') || copy.contains('nutrient') || copy.contains('vegetable') || copy.contains('topping')) {
    return (AppIcons.leafFill, isDark ? theme.success : _plantBenefitAccent);
  }

  final icon = _getBenefitIcon(benefit.icon);
  final accent = icon == AppIcons.heartFill
      ? (isDark ? theme.error : _proteinBenefitAccent)
      : icon == AppIcons.trendDownFill || icon == AppIcons.flameFill
      ? (isDark ? theme.warning : _grainBenefitAccent)
      : (isDark ? theme.success : _plantBenefitAccent);
  return (icon, accent);
}

IconData _getBenefitIcon(String iconStr) {
  switch (iconStr.toLowerCase()) {
    case 'heart':
      return AppIcons.heartFill;
    case 'dumbbell':
    case 'muscle':
      return AppIcons.barbellFill;
    case 'arrow_down':
    case 'trending_down':
      return AppIcons.trendDownFill;
    case 'fiber':
    case 'sprout':
      return AppIcons.plantFill;
    case 'leaf':
      return AppIcons.leafFill;
    case 'flame':
      return AppIcons.flameFill;
    default:
      return AppIcons.checkCircleFill;
  }
}
