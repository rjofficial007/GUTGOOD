import 'dart:ui' as ui;

import 'package:gutgood/core/constants/app_sizes.dart';
import 'package:gutgood/core/theme/app_text_styles.dart';
import 'package:gutgood/core/utils/responsive.dart';
import 'package:gutgood/features/insights/presentation/widgets/score_data_resolver.dart';
import 'package:material_ui/material_ui.dart';

/// Shared GutGood score card shell used on Insights and Score Breakdown.
class GenzGutScoreCard extends StatelessWidget {
  const GenzGutScoreCard({super.key, required this.score, required this.hasScore, required this.tagResult, required this.content});

  final int score;
  final bool hasScore;
  final GutScoreTagResult tagResult;
  final Widget content;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    decoration: BoxDecoration(
      color: const Color(0xFF4F6BFF),
      borderRadius: BorderRadius.circular(30.w),
      boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.08), blurRadius: 18.w, offset: Offset(0, 8.w))],
    ),
    clipBehavior: Clip.hardEdge,
    child: DecoratedBox(
      decoration: BoxDecoration(
        gradient: RadialGradient(center: Alignment.topRight, radius: 1.2, colors: [Colors.white.withValues(alpha: 0.3), Colors.transparent], stops: const [0.0, 0.58]),
      ),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            right: -8.w,
            top: 8.w,
            child: Transform.rotate(
              angle: 0.14,
              child: GenzScoreCardArt(asset: 'assets/images/a-calendar.webp', width: 120.w, height: 120.w),
            ),
          ),
          Padding(
            padding: EdgeInsets.all(20.w),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'GUTGOOD SCORE',
                  style: AppTextStyles.resolve(AppTextRole.caption, weight: AppTextWeight.bold, letterSpacing: 1.2).copyWith(color: Colors.white.withValues(alpha: 0.78)),
                ),
                Gap.h10,
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(hasScore ? '$score' : '0', style: AppTextStyles.genzMetricScoreSecondary.copyWith(color: Colors.white)),
                    Gap.w4,
                    Padding(
                      padding: EdgeInsets.only(bottom: 6.w),
                      child: Text('/100', style: AppTextStyles.genzMetricDenominator.copyWith(color: Colors.white.withValues(alpha: 0.78))),
                    ),
                  ],
                ),
                Gap.h14,
                GenzScoreCardSticker(text: tagResult.text, tone: tagResult.tone),
                Gap.h20,
                content,
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class GenzScoreCardSticker extends StatelessWidget {
  const GenzScoreCardSticker({super.key, required this.text, this.tone = GenzTone.lime, this.angle = -0.05});

  final String text;
  final GenzTone tone;
  final double angle;

  @override
  Widget build(BuildContext context) {
    var bg = const Color(0xFFC9FF3B);
    var fg = const Color(0xFF0B0B12);
    var shadow = const Color(0xFF0B0B12);

    if (tone == GenzTone.ink) {
      bg = const Color(0xFF0B0B12);
      fg = const Color(0xFFC9FF3B);
      shadow = Colors.white.withValues(alpha: 0.25);
    } else if (tone == GenzTone.blue) {
      bg = Colors.white;
      fg = const Color(0xFF0B0B12);
    } else if (tone == GenzTone.pink) {
      bg = const Color(0xFFFF5E8C);
      fg = Colors.white;
    }

    return Transform.rotate(
      angle: angle,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 11.w, vertical: 6.w),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(11.w),
          boxShadow: [BoxShadow(color: shadow, offset: Offset(0, 3.w))],
        ),
        child: Text(text, style: AppTextStyles.genzSticker.copyWith(color: fg)),
      ),
    );
  }
}

class GenzScoreCardArt extends StatelessWidget {
  const GenzScoreCardArt({super.key, required this.asset, required this.width, required this.height});

  final String asset;
  final double width;
  final double height;

  Widget _tinted(Color color) => ColorFiltered(
    colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
    child: Image.asset(asset, fit: BoxFit.contain),
  );

  @override
  Widget build(BuildContext context) => SizedBox(
    width: width,
    height: height,
    child: Stack(
      fit: StackFit.expand,
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          child: Transform.translate(
            offset: const Offset(2, 12),
            child: ImageFiltered(imageFilter: ui.ImageFilter.blur(sigmaX: 14, sigmaY: 14), child: _tinted(Colors.black.withValues(alpha: 0.28))),
          ),
        ),
        for (final offset in const [Offset(2, 0), Offset(-2, 0), Offset(0, 2), Offset(0, -2)])
          Positioned.fill(
            child: Transform.translate(offset: offset, child: _tinted(Colors.white)),
          ),
        Positioned.fill(child: Image.asset(asset, fit: BoxFit.contain)),
      ],
    ),
  );
}
