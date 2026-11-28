import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:gutgood/core/constants/app_icons.dart';
import 'package:gutgood/core/constants/app_sizes.dart';
import 'package:gutgood/core/constants/app_strings.dart';
import 'package:gutgood/core/models/models.dart';
import 'package:gutgood/core/theme/app_color_scheme.dart';
import 'package:gutgood/core/theme/app_text_styles.dart';
import 'package:gutgood/core/utils/responsive.dart';
import 'package:gutgood/features/history/presentation/providers/history_notifier.dart';
import 'package:gutgood/features/insights/domain/models/food_pattern_summary.dart';
import 'package:gutgood/features/insights/presentation/widgets/score_data_resolver.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class ScoreBreakdownScreen extends StatefulWidget {
  const ScoreBreakdownScreen({super.key, this.insight});

  final AIInsight? insight;

  @override
  State<ScoreBreakdownScreen> createState() => _ScoreBreakdownScreenState();
}

class _ScoreBreakdownScreenState extends State<ScoreBreakdownScreen> {
  HistoryNotifier? _scanQueryNotifier;
  DateTime? _scanQueryFrom;
  DateTime? _scanQueryThrough;
  Future<List<ScanResult>>? _confirmedScansFuture;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final colors = context.appColorScheme;
    final data = widget.insight ?? AIInsight(gutScore: 0, hasGutScore: false, updatedAt: DateTime.now(), status: AIInsight.statusInsufficientData);
    final historyNotifier = _tryGetHistoryNotifier(context);
    final scoreRecord = ScoreDataResolver.resolveRecord(context);
    final score = ScoreDataResolver.resolveScore(context, data);
    final hasScore = ScoreDataResolver.hasScore(context, data);
    final (periodFrom, periodThrough) = _resolveScoreFactorPeriod(scoreRecord: scoreRecord, insight: data);
    final confirmedScansFuture = _getConfirmedScansFuture(historyNotifier: historyNotifier, from: periodFrom, through: periodThrough);
    final recap = data.weeklyRecap;
    final recapWeekStart = recap?.periodFrom == null ? null : _scoreWeekStart(recap!.periodFrom!.toLocal());
    final currentWeekStart = _scoreWeekStart(DateTime.now());
    final hasPreviousWeekScore = recapWeekStart != null && recapWeekStart.isBefore(currentWeekStart) && (recap?.scoredDayCount ?? 0) > 0 && recap?.avgScore != null;
    final scoreTag = ScoreDataResolver.resolveTag(hasScore: hasScore, scoreRecord: scoreRecord, scoreDiff: data.scoreDiff, hasPreviousWeekScore: hasPreviousWeekScore);
    final background = isDark ? colors.screenBackground : const Color(0xFFFBF8F4);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
        statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
      ),
      child: Scaffold(
        backgroundColor: background,
        body: Stack(
          children: [
            _BlurredBackground(isDark: isDark),
            SafeArea(
              bottom: false,
              child: Stack(
                children: [
                  ListView(
                    padding: EdgeInsets.only(top: 72.w, bottom: 32.w),
                    children: [
                      Padding(
                        padding: EdgeInsets.symmetric(horizontal: 20.w),
                        child: Text(
                          'Why this score?',
                          textAlign: TextAlign.center,
                          style: AppTextStyles.fromSize(32.w, weight: AppTextWeight.heavy, height: 1.1, letterSpacing: -1.2.w).copyWith(color: colors.textPrimary),
                        ),
                      ),
                      Gap.h10,
                      Padding(
                        padding: EdgeInsets.symmetric(horizontal: 54.w),
                        child: Text(
                          'Here’s what’s influencing your GutGood Score right now.',
                          textAlign: TextAlign.center,
                          style: AppTextStyles.fromSize(18.w, height: 1.3).copyWith(color: colors.textSecondary),
                        ),
                      ),
                      SizedBox(height: 18.w),
                      _ScoreCard(score: score, hasScore: hasScore, label: scoreTag.text, tagTone: scoreTag.tone, isDark: isDark),
                      Gap.h14,
                      FutureBuilder<List<ScanResult>>(
                        future: confirmedScansFuture,
                        builder: (context, snapshot) {
                          if (snapshot.connectionState != ConnectionState.done) {
                            return Column(
                              children: [
                                for (var index = 0; index < 4; index++) _FactorLoadingCard(isDark: isDark),
                                Gap.h4,
                                _ImproveCard(description: 'Loading recent food details…', isDark: isDark),
                              ],
                            );
                          }

                          final failed = snapshot.hasError;
                          final confirmedScans = snapshot.data ?? const <ScanResult>[];
                          final factors = failed ? _unavailableFactorInsights() : _buildScoreFactorInsights(confirmedScans);
                          final improvementCopy = failed
                              ? 'Recent food details could not be loaded. Reopen this screen to try again.'
                              : _resolveImprovementCopy(factors: factors, scanCount: confirmedScans.length, hasScore: hasScore);
                          return Column(
                            children: [
                              for (final factor in factors) _FactorCard(factor: factor, isDark: isDark),
                              Gap.h4,
                              _ImproveCard(description: improvementCopy, isDark: isDark),
                            ],
                          );
                        },
                      ),
                    ],
                  ),
                  Positioned(
                    left: 14.w,
                    top: 8.w,
                    child: _BackButton(isDark: isDark),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<List<ScanResult>> _getConfirmedScansFuture({required HistoryNotifier? historyNotifier, required DateTime from, required DateTime through}) {
    if (identical(_scanQueryNotifier, historyNotifier) && _scanQueryFrom?.isAtSameMomentAs(from) == true && _scanQueryThrough?.isAtSameMomentAs(through) == true && _confirmedScansFuture != null) {
      return _confirmedScansFuture!;
    }

    _scanQueryNotifier = historyNotifier;
    _scanQueryFrom = from;
    _scanQueryThrough = through;
    _confirmedScansFuture = historyNotifier == null ? Future.value(const <ScanResult>[]) : historyNotifier.loadConfirmedFoodScansForPeriod(from: from, through: through);
    return _confirmedScansFuture!;
  }
}

class _BlurredBackground extends StatelessWidget {
  const _BlurredBackground({required this.isDark});

  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final base = isDark ? context.appColorScheme.screenBackground : const Color(0xFFFBF8F4);
    final opacity = isDark ? 0.12 : 0.72;

    Widget blob(double x, double y, double diameter, Color color) => Positioned(
      left: x,
      top: y,
      child: Container(
        width: diameter,
        height: diameter,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: color.withValues(alpha: opacity),
        ),
      ),
    );

    return Positioned.fill(
      child: ImageFiltered(
        imageFilter: ImageFilter.blur(sigmaX: isDark ? 10 : 15, sigmaY: isDark ? 10 : 15, tileMode: TileMode.decal),
        child: Stack(
          children: [
            Container(color: base),
            blob(-70.w, size.height * 0.16, 190.w, const Color(0xFFC9D2FA)),
            blob(-60.w, size.height * 0.34, 170.w, const Color(0xFFF9C6D8)),
            blob(size.width - 70.w, size.height * 0.10, 150.w, const Color(0xFFFFD6BE)),
            blob(size.width - 40.w, size.height * 0.22, 150.w, const Color(0xFFD3DDFB)),
            blob(size.width * 0.3, size.height * 0.85, 260.w, const Color(0xFFE3E6FA)),
          ],
        ),
      ),
    );
  }
}

class _BackButton extends StatelessWidget {
  const _BackButton({required this.isDark});

  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColorScheme;
    return Material(
      color: Colors.transparent,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: () => Navigator.of(context).maybePop(),
        child: Container(
          width: 46.w,
          height: 46.w,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: isDark ? colors.elevatedSurface.withValues(alpha: 0.94) : Colors.white.withValues(alpha: 0.92),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.16 : 0.05),
                blurRadius: 12.w,
                offset: Offset(0, 3.w),
              ),
            ],
          ),
          child: Icon(AppIcons.arrowLeft, size: 22.w, color: colors.textPrimary),
        ),
      ),
    );
  }
}

class _ScoreCard extends StatelessWidget {
  const _ScoreCard({required this.score, required this.hasScore, required this.label, required this.tagTone, required this.isDark});

  final int score;
  final bool hasScore;
  final String label;
  final GenzTone tagTone;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColorScheme;
    final (tagBackground, tagForeground) = switch (tagTone) {
      GenzTone.lime => (const Color(0xFFC9FF3B), const Color(0xFF0B0B12)),
      GenzTone.ink => (const Color(0xFF0B0B12), const Color(0xFFC9FF3B)),
      GenzTone.blue => (Colors.white, const Color(0xFF0B0B12)),
      GenzTone.pink => (const Color(0xFFFF5E8C), Colors.white),
      GenzTone.lilac => (const Color(0xFFE7DFFF), const Color(0xFF0B0B12)),
    };
    final tagBorder = tagTone == GenzTone.blue ? colors.borderSubtle : Colors.white.withValues(alpha: isDark ? 0.18 : 0.5);

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 16.w),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(32.w),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 14.w, sigmaY: 14.w),
          child: Container(
            width: double.infinity,
            padding: EdgeInsets.fromLTRB(14.w, 17.w, 14.w, 15.w),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(32.w),
              color: isDark ? colors.elevatedSurface.withValues(alpha: 0.68) : Colors.white.withValues(alpha: 0.35),
              border: Border.all(color: isDark ? colors.borderSubtle.withValues(alpha: 0.9) : Colors.white.withValues(alpha: 0.85), width: 1.5.w),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.12 : 0.03),
                  blurRadius: 20.w,
                  offset: Offset(0, 6.w),
                ),
              ],
            ),
            child: Column(
              children: [
                Text(AppStrings.yourGutGoodScoreTitle, style: AppTextStyles.fromSize(17.w).copyWith(color: colors.textSecondary)),
                Gap.h4,
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      hasScore ? '$score' : '—',
                      style: AppTextStyles.fromSize(78.w, weight: AppTextWeight.black, height: 1.05, letterSpacing: -4.w).copyWith(color: colors.textPrimary),
                    ),
                    if (hasScore) ...[Gap.w4, Text('/100', style: AppTextStyles.fromSize(25.w).copyWith(color: colors.textMuted))],
                  ],
                ),
                Gap.h6,
                ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: 280.w),
                  child: Container(
                    padding: EdgeInsets.symmetric(horizontal: 28.w, vertical: 7.w),
                    decoration: BoxDecoration(
                      color: tagBackground,
                      borderRadius: BorderRadius.circular(30.w),
                      border: Border.all(color: tagBorder, width: 1.w),
                    ),
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: AppTextStyles.fromSize(16.w, weight: AppTextWeight.bold).copyWith(color: tagForeground),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FactorCard extends StatelessWidget {
  const _FactorCard({required this.factor, required this.isDark});

  final _ScoreFactorInsight factor;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColorScheme;
    final (accent, softAccent) = switch (factor.tone) {
      _FactorTone.concern => (colors.error, colors.softError),
      _FactorTone.moderate => (colors.warning, colors.softWarning),
      _FactorTone.positive => (colors.success, colors.softSuccess),
      _FactorTone.neutral => (colors.info, colors.softInfo),
    };

    return Padding(
      padding: EdgeInsets.fromLTRB(16.w, 0, 16.w, 7.w),
      child: Container(
        padding: EdgeInsets.fromLTRB(10.w, 10.w, 10.w, 10.w),
        decoration: BoxDecoration(
          color: isDark ? colors.elevatedSurface.withValues(alpha: 0.95) : Colors.white.withValues(alpha: 0.82),
          borderRadius: BorderRadius.circular(26.w),
          border: isDark ? Border.all(color: colors.borderSubtle) : null,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.12 : 0.03),
              blurRadius: 16.w,
              offset: Offset(0, 4.w),
            ),
          ],
        ),
        child: Row(
          children: [
            Image.asset(factor.iconAsset, width: 52.w, height: 52.w, fit: BoxFit.contain),
            Gap.w12,
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    factor.title,
                    style: AppTextStyles.fromSize(16.w, weight: AppTextWeight.bold, letterSpacing: -0.3.w).copyWith(color: colors.textPrimary),
                  ),
                  Gap.h2,
                  Text(factor.description, style: AppTextStyles.fromSize(14.w, height: 1.25).copyWith(color: colors.textSecondary)),
                ],
              ),
            ),
            Gap.w8,
            Container(
              constraints: BoxConstraints(minWidth: 68.w, maxWidth: 88.w),
              padding: EdgeInsets.symmetric(horizontal: 7.w, vertical: 7.w),
              alignment: Alignment.center,
              decoration: BoxDecoration(color: softAccent, borderRadius: BorderRadius.circular(20.w)),
              child: Text(
                factor.badge,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: AppTextStyles.fromSize(13.w, weight: AppTextWeight.semibold).copyWith(color: accent),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FactorLoadingCard extends StatelessWidget {
  const _FactorLoadingCard({required this.isDark});

  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColorScheme;
    final placeholder = isDark ? colors.borderSubtle : const Color(0xFFECEAF0);
    return Padding(
      padding: EdgeInsets.fromLTRB(16.w, 0, 16.w, 7.w),
      child: Container(
        height: 72.w,
        padding: EdgeInsets.all(10.w),
        decoration: BoxDecoration(
          color: isDark ? colors.elevatedSurface : Colors.white.withValues(alpha: 0.82),
          borderRadius: BorderRadius.circular(26.w),
          border: isDark ? Border.all(color: colors.borderSubtle) : null,
        ),
        child: Row(
          children: [
            Container(
              width: 52.w,
              height: 52.w,
              decoration: BoxDecoration(shape: BoxShape.circle, color: placeholder),
            ),
            Gap.w12,
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 104.w,
                    height: 12.w,
                    decoration: BoxDecoration(color: placeholder, borderRadius: BorderRadius.circular(8.w)),
                  ),
                  Gap.h8,
                  Container(
                    width: 164.w,
                    height: 9.w,
                    decoration: BoxDecoration(color: placeholder, borderRadius: BorderRadius.circular(8.w)),
                  ),
                ],
              ),
            ),
            Gap.w8,
            Container(
              width: 68.w,
              height: 28.w,
              decoration: BoxDecoration(color: placeholder, borderRadius: BorderRadius.circular(20.w)),
            ),
          ],
        ),
      ),
    );
  }
}

class _ImproveCard extends StatelessWidget {
  const _ImproveCard({required this.description, required this.isDark});

  final String description;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColorScheme;
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 16.w),
      child: Container(
        padding: EdgeInsets.fromLTRB(14.w, 16.w, 16.w, 16.w),
        decoration: BoxDecoration(
          color: isDark ? colors.softInfo.withValues(alpha: 0.8) : const Color(0xFFE9ECFA).withValues(alpha: 0.9),
          borderRadius: BorderRadius.circular(26.w),
          border: isDark ? Border.all(color: colors.borderSubtle) : null,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: EdgeInsets.only(top: 6.w),
              child: Container(
                width: 46.w,
                height: 46.w,
                decoration: BoxDecoration(shape: BoxShape.circle, color: isDark ? colors.info.withValues(alpha: 0.18) : const Color(0xFFDCE4FA)),
                child: Icon(AppIcons.signalCellular, size: 30.w, color: colors.info),
              ),
            ),
            Gap.w14,
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Room to improve',
                    style: AppTextStyles.fromSize(16.w, weight: AppTextWeight.bold, letterSpacing: -0.3.w).copyWith(color: colors.textPrimary),
                  ),
                  Gap.h4,
                  Text(description, style: AppTextStyles.fromSize(14.w, height: 1.25).copyWith(color: colors.textSecondary)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

enum _FactorTone { concern, moderate, positive, neutral }

class _ScoreFactorInsight {
  const _ScoreFactorInsight({required this.title, required this.description, required this.badge, required this.iconAsset, required this.tone});

  final String title;
  final String description;
  final String badge;
  final String iconAsset;
  final _FactorTone tone;

  bool get hasData => badge != 'No data';
}

(DateTime, DateTime) _resolveScoreFactorPeriod({required GutScoreRecord? scoreRecord, required AIInsight insight}) {
  final now = DateTime.now();
  final periodStart = scoreRecord?.continuityPeriodFrom ?? scoreRecord?.periodFrom ?? insight.periodFrom ?? now.subtract(const Duration(days: 27));
  final recordedEnd = scoreRecord?.continuityPeriodTo ?? scoreRecord?.createdAt ?? insight.periodTo ?? now;
  final periodEnd = recordedEnd.isAfter(now) ? now : recordedEnd;
  if (periodEnd.isBefore(periodStart)) return (periodEnd.subtract(const Duration(days: 27)), periodEnd);
  return (periodStart, periodEnd);
}

List<_ScoreFactorInsight> _unavailableFactorInsights() => const [
  _ScoreFactorInsight(
    title: 'Added sugars',
    description: 'Recent food details could not be loaded.',
    badge: 'No data',
    iconAsset: 'assets/images/score_breakdown/added_sugars_icon.webp',
    tone: _FactorTone.neutral,
  ),
  _ScoreFactorInsight(
    title: 'Additives',
    description: 'Recent food details could not be loaded.',
    badge: 'No data',
    iconAsset: 'assets/images/score_breakdown/additives_icon.webp',
    tone: _FactorTone.neutral,
  ),
  _ScoreFactorInsight(
    title: 'Sodium',
    description: 'Recent food details could not be loaded.',
    badge: 'No data',
    iconAsset: 'assets/images/score_breakdown/sodium_icon.webp',
    tone: _FactorTone.neutral,
  ),
  _ScoreFactorInsight(
    title: 'Fiber & whole foods',
    description: 'Recent food details could not be loaded.',
    badge: 'No data',
    iconAsset: 'assets/images/score_breakdown/fiber_whole_foods_icon.webp',
    tone: _FactorTone.neutral,
  ),
];

List<_ScoreFactorInsight> _buildScoreFactorInsights(List<ScanResult> scans) {
  const sugarIcon = 'assets/images/score_breakdown/added_sugars_icon.webp';
  const additivesIcon = 'assets/images/score_breakdown/additives_icon.webp';
  const sodiumIcon = 'assets/images/score_breakdown/sodium_icon.webp';
  const fiberIcon = 'assets/images/score_breakdown/fiber_whole_foods_icon.webp';
  final sugars =
      _buildNutrientLevelFactor(scans: scans, title: 'Added sugars', iconAsset: sugarIcon, valueFor: (scan) => scan.effectiveNutrientLevels.sugars) ??
      _noDataFactor(title: 'Added sugars', iconAsset: sugarIcon);
  final additives = _buildAdditivesFactor(scans) ?? _noDataFactor(title: 'Additives', iconAsset: additivesIcon);
  final sodium =
      _buildNutrientLevelFactor(scans: scans, title: 'Sodium', iconAsset: sodiumIcon, valueFor: (scan) => scan.effectiveNutrientLevels.salt) ?? _noDataFactor(title: 'Sodium', iconAsset: sodiumIcon);

  return [sugars, additives, sodium, _buildFiberAndProcessingFactor(scans, iconAsset: fiberIcon)];
}

_ScoreFactorInsight _noDataFactor({required String title, required String iconAsset}) =>
    _ScoreFactorInsight(title: title, description: 'Not enough recent scan data yet.', badge: 'No data', iconAsset: iconAsset, tone: _FactorTone.neutral);

_ScoreFactorInsight? _buildNutrientLevelFactor({required List<ScanResult> scans, required String title, required String iconAsset, required String? Function(ScanResult scan) valueFor}) {
  final levels = scans.map((scan) => _normalizeNutrientLevel(valueFor(scan))).where((level) => level != null).cast<_NutrientLevel>().toList();
  if (levels.isEmpty) return null;

  final highCount = levels.where((level) => level == _NutrientLevel.high).length;
  final moderateCount = levels.where((level) => level == _NutrientLevel.moderate).length;
  final tone = highCount > 0
      ? _FactorTone.concern
      : moderateCount > 0
      ? _FactorTone.moderate
      : _FactorTone.positive;
  final badge = highCount > 0
      ? 'Higher'
      : moderateCount > 0
      ? 'Moderate'
      : 'Good';
  final description = highCount > 0
      ? 'Higher than ideal in your recent meals.'
      : moderateCount > 0
      ? 'Moderate amount in your recent meals.'
      : 'Mostly low in your recent meals.';

  return _ScoreFactorInsight(title: title, description: description, badge: badge, iconAsset: iconAsset, tone: tone);
}

enum _NutrientLevel { high, moderate, low }

_NutrientLevel? _normalizeNutrientLevel(String? raw) {
  final value = raw?.trim().toLowerCase().replaceAll('_', '-');
  return switch (value) {
    'high' || 'very-high' || 'poor' => _NutrientLevel.high,
    'moderate' || 'medium' => _NutrientLevel.moderate,
    'low' || 'very-low' || 'good' => _NutrientLevel.low,
    _ => null,
  };
}

_ScoreFactorInsight? _buildAdditivesFactor(List<ScanResult> scans) {
  final evidence = scans.where((scan) => scan.additiveDataReliable == true || scan.additiveItems.isNotEmpty || scan.novaGroup != null).toList();
  if (evidence.isEmpty) return null;

  final concerns = evidence.expand((scan) => scan.additiveConcerns).toList();
  final additiveOccurrences = evidence.fold<int>(0, (count, scan) => count + scan.additiveItems.map((item) => item.trim().toUpperCase()).where((item) => item.isNotEmpty).toSet().length);
  final higherFoodCount = evidence.where((scan) => scan.additiveConcerns.any((item) => item.level == AdditiveConcernLevel.higher) || scan.novaGroup == '4').length;
  final moderateFoodCount = evidence.where((scan) => scan.additiveConcerns.any((item) => item.level == AdditiveConcernLevel.moderate) || scan.novaGroup == '3').length;
  final hasUnknown = concerns.any((item) => item.level == AdditiveConcernLevel.unknown);

  final _FactorTone tone;
  final String badge;
  final String description;
  if (higherFoodCount > 0) {
    tone = _FactorTone.concern;
    badge = 'Higher';
    description = 'Higher than ideal in your recent meals.';
  } else if (moderateFoodCount > 0) {
    tone = _FactorTone.moderate;
    badge = 'Moderate';
    description = 'Moderate amount in your recent meals.';
  } else if (additiveOccurrences >= 2) {
    tone = _FactorTone.moderate;
    badge = 'Moderate';
    description = 'Moderate amount in your recent meals.';
  } else if (hasUnknown) {
    tone = _FactorTone.neutral;
    badge = 'No data';
    description = 'Additive ratings are limited for your recent foods.';
  } else {
    tone = _FactorTone.positive;
    badge = 'Good';
    description = 'Mostly low in your recent meals.';
  }

  return _ScoreFactorInsight(title: 'Additives', description: description, badge: badge, iconAsset: 'assets/images/score_breakdown/additives_icon.webp', tone: tone);
}

_ScoreFactorInsight _buildFiberAndProcessingFactor(List<ScanResult> scans, {required String iconAsset}) {
  final fiberCount = scans.where((scan) {
    final fiber = scan.nutrients?.fiber;
    final hasGramFiber = fiber != null && fiber > 0;
    final includesFiber = FoodPatternMeal.fromScan(scan).includesFiber;
    final hasFiberTags = scan.foodTags.any((tag) {
      final t = tag.toLowerCase();
      return t.contains('fiber') || t.contains('whole grain') || t.contains('legume');
    });
    return hasGramFiber || includesFiber || hasFiberTags;
  }).length;

  final novaGroups = scans.map((scan) => int.tryParse(scan.novaGroup ?? '')).whereType<int>().where((group) => group >= 1 && group <= 4).toList();

  if (fiberCount == 0 && novaGroups.isEmpty) {
    return _noDataFactor(title: 'Fiber & whole foods', iconAsset: iconAsset);
  }

  final simpleGroupCount = novaGroups.where((group) => group <= 2).length;
  final ultraProcessedCount = novaGroups.where((group) => group == 4).length;

  final _FactorTone tone;
  final String badge;
  final String description;

  if (fiberCount > 0 || simpleGroupCount > ultraProcessedCount) {
    tone = _FactorTone.positive;
    badge = 'Good';
    description = fiberCount > 0
        ? 'Fiber and whole food choices detected in your recent logs.'
        : 'More whole and lightly processed foods in your recent logs.';
  } else if (ultraProcessedCount > simpleGroupCount) {
    tone = _FactorTone.concern;
    badge = 'Higher';
    description = 'More highly processed foods in your recent logs.';
  } else {
    tone = _FactorTone.moderate;
    badge = 'Moderate';
    description = 'A mix of processing levels in your recent foods.';
  }

  return _ScoreFactorInsight(title: 'Fiber & whole foods', description: description, badge: badge, iconAsset: iconAsset, tone: tone);
}

String _resolveImprovementCopy({required List<_ScoreFactorInsight> factors, required int scanCount, required bool hasScore}) {
  if (scanCount == 0) {
    return hasScore ? 'Your saved score carries forward. New confirmed food scans will add recent details here.' : 'Log and confirm food scans with scores to build your first score breakdown.';
  }

  final availableFactors = factors.where((factor) => factor.hasData).toList();
  if (availableFactors.isEmpty) {
    return 'Your recent scored foods do not include enough nutrition or ingredient detail for specific signals yet.';
  }

  final concerns = availableFactors.where((factor) => factor.tone == _FactorTone.concern).toList();
  if (concerns.isNotEmpty) {
    final labels = concerns.map((factor) => factor.title.toLowerCase()).join(' and ');
    return 'Recent food details show higher readings for $labels. Keep logging to follow these signals over time.';
  }

  final moderate = availableFactors.where((factor) => factor.tone == _FactorTone.moderate).toList();
  if (moderate.isNotEmpty) {
    final labels = moderate.map((factor) => factor.title.toLowerCase()).join(' and ');
    return 'Recent foods show moderate readings for $labels. Keep logging to follow the trend.';
  }

  final trackedSignals = availableFactors.where((factor) => factor.badge != 'No data' && {'Added sugars', 'Sodium', 'Additives'}.contains(factor.title)).toList();
  if (trackedSignals.isEmpty) {
    return 'Available scan details are limited. Keep logging to build a clearer picture.';
  }

  final labels = trackedSignals.map((factor) => factor.title.toLowerCase()).join(', ');
  return 'No higher readings were recorded for $labels in the available food details. Keep logging to follow the trend.';
}

DateTime _scoreWeekStart(DateTime date) {
  final day = DateTime(date.year, date.month, date.day);
  return day.subtract(Duration(days: day.weekday - DateTime.monday));
}

HistoryNotifier? _tryGetHistoryNotifier(BuildContext context) {
  try {
    return context.watch<HistoryNotifier>();
  } on ProviderNotFoundException {
    return null;
  }
}
