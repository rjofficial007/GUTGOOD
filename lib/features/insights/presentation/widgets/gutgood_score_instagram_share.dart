import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gutgood/core/constants/app_assets.dart';
import 'package:gutgood/core/theme/app_text_styles.dart';
import 'package:gutgood/features/insights/presentation/widgets/score_data_resolver.dart';
import 'package:share_plus/share_plus.dart';

const _ink = Color(0xFF0B0B12);
const _blue = Color(0xFF4F6BFF);
const _lime = Color(0xFFC9FF3B);

Future<void> shareGutGoodScoreImage(BuildContext context, {required int score, required bool hasScore, required GutScoreTagResult tagResult, required List<double> weeklyScores}) async {
  try {
    final imageBytes = await _renderInstagramScoreImage(score: score, hasScore: hasScore, tagResult: tagResult, weeklyScores: weeklyScores);
    if (!context.mounted) return;

    final renderObject = context.findRenderObject();
    final origin = renderObject is RenderBox && renderObject.hasSize ? renderObject.localToGlobal(Offset.zero) & renderObject.size : null;
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile.fromData(imageBytes, mimeType: 'image/png', name: 'gutgood-score.png')],
        fileNameOverrides: const ['gutgood-score.png'],
        sharePositionOrigin: origin,
      ),
    );
  } catch (error) {
    debugPrint('GutGood score image share failed: $error');
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not prepare your score image. Please try again.')));
    }
  }
}

Future<Uint8List> _renderInstagramScoreImage({required int score, required bool hasScore, required GutScoreTagResult tagResult, required List<double> weeklyScores}) async {
  const size = Size(1080, 1350);
  final appIconImage = await _loadPosterAppIcon();
  try {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder, Offset.zero & size);
    _GutGoodScorePosterPainter(score: score, hasScore: hasScore, tagResult: tagResult, weeklyScores: weeklyScores, appIconImage: appIconImage).paint(canvas, size);

    final picture = recorder.endRecording();
    try {
      final image = await picture.toImage(size.width.toInt(), size.height.toInt());
      try {
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        if (data == null) throw StateError('Failed to encode GutGood score image.');
        return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
      } finally {
        image.dispose();
      }
    } finally {
      picture.dispose();
    }
  } finally {
    appIconImage.dispose();
  }
}

Future<ui.Image> _loadPosterAppIcon() async {
  final assetData = await rootBundle.load(AppAssets.appIconBg);
  final codec = await ui.instantiateImageCodec(assetData.buffer.asUint8List(assetData.offsetInBytes, assetData.lengthInBytes));
  try {
    return (await codec.getNextFrame()).image;
  } finally {
    codec.dispose();
  }
}

class _GutGoodScorePosterPainter {
  const _GutGoodScorePosterPainter({required this.score, required this.hasScore, required this.tagResult, required this.weeklyScores, required this.appIconImage});

  final int score;
  final bool hasScore;
  final GutScoreTagResult tagResult;
  final List<double> weeklyScores;
  final ui.Image appIconImage;

  void paint(Canvas canvas, Size size) {
    final imageRect = Offset.zero & size;
    canvas
      ..drawRect(imageRect, Paint()..shader = ui.Gradient.linear(Offset.zero, Offset(size.width, size.height), const [Color(0xFF536BF2), _blue, Color(0xFF2A36BA)], const [0, 0.48, 1]))
      ..drawRect(imageRect, Paint()..shader = ui.Gradient.radial(const Offset(910, 180), 720, const [Color(0x558EA0FF), Color(0x004F6BFF)], const [0, 1]))
      ..drawRect(imageRect, Paint()..shader = ui.Gradient.radial(const Offset(140, 1150), 680, const [Color(0x33FF5FA8), Color(0x00FF5FA8)], const [0, 1]));

    const iconTarget = Rect.fromLTWH(870, 62, 104, 150);
    canvas.drawImageRect(
      appIconImage,
      Rect.fromLTWH(0, 0, appIconImage.width.toDouble(), appIconImage.height.toDouble()),
      iconTarget,
      Paint()
        ..filterQuality = FilterQuality.high
        ..colorFilter = const ColorFilter.mode(Colors.white, BlendMode.srcIn), // Changed appIcon color to white
    );

    _drawText(canvas, 'GUTGOOD', const Offset(112, 105), AppTextStyles.genzSubheading.copyWith(fontSize: 34, letterSpacing: 2.5, color: Colors.white));
    _drawText(
      canvas,
      'YOUR WEEKLY SCORE',
      const Offset(112, 162),
      AppTextStyles.resolve(AppTextRole.caption, weight: AppTextWeight.bold, letterSpacing: 3).copyWith(fontSize: 24, color: Colors.white.withValues(alpha: 0.78)),
    );

    final scoreText = hasScore ? '$score' : '0';
    const scoreOffset = Offset(112, 230);
    final scorePainter = _layoutText(
      scoreText,
      AppTextStyles.genzMetricScoreSecondary.copyWith(fontSize: 245, height: 0.84, color: Colors.white, fontFeatures: const [ui.FontFeature.tabularFigures()]),
      maxWidth: 660,
    );
    final scoreMetrics = scorePainter.computeLineMetrics().first;
    scorePainter.paint(canvas, scoreOffset);

    final denominatorPainter = _layoutText('/100', AppTextStyles.genzMetricDenominator.copyWith(fontSize: 66, color: Colors.white.withValues(alpha: 0.8)), maxWidth: 220);
    final denominatorBaseline = denominatorPainter.computeLineMetrics().first.baseline;
    denominatorPainter.paint(canvas, Offset(scoreOffset.dx + scoreMetrics.width + 16, scoreOffset.dy + scoreMetrics.baseline - denominatorBaseline));

    final tagBackground = switch (tagResult.tone) {
      GenzTone.ink => _ink,
      GenzTone.blue => Colors.white,
      GenzTone.pink => const Color(0xFFFF5E8C),
      GenzTone.lilac => const Color(0xFFD8C8FF),
      _ => _lime,
    };
    final tagForeground = switch (tagResult.tone) {
      GenzTone.ink => _lime,
      GenzTone.pink => Colors.white,
      _ => _ink,
    };
    final tagStyle = AppTextStyles.genzSticker.copyWith(fontSize: 27, color: tagForeground);
    final tagTextWidth = _measureTextWidth(tagResult.text, tagStyle, maxWidth: 760);
    final tagRect = RRect.fromRectAndRadius(Rect.fromLTWH(112, 535, tagTextWidth + 54, 72), const Radius.circular(20));
    canvas
      ..drawRRect(tagRect.shift(const Offset(0, 5)), Paint()..color = _ink.withValues(alpha: 0.16))
      ..drawRRect(tagRect, Paint()..color = tagBackground);
    _drawText(canvas, tagResult.text, const Offset(139, 553), tagStyle, maxWidth: 760);

    _drawText(
      canvas,
      'YOUR WEEK, AT A GLANCE',
      const Offset(112, 690),
      AppTextStyles.resolve(AppTextRole.caption, weight: AppTextWeight.bold, letterSpacing: 2.4).copyWith(fontSize: 23, color: Colors.white.withValues(alpha: 0.82)),
    );
    _drawWeeklyBars(canvas);

    _drawText(
      canvas,
      hasScore ? 'small habits, seen over time.' : 'start logging to find your baseline.',
      const Offset(112, 1110),
      AppTextStyles.genzCardDescription.copyWith(fontSize: 33, color: Colors.white.withValues(alpha: 0.9)),
      maxWidth: 850,
    );

    const footerX = 112.0;
    const footerY = 1190.0;
    const footerHeight = 64.0;
    const footerHorizontalPadding = 36.0;
    final footerStyle = AppTextStyles.genzButtonLabel.copyWith(fontSize: 34, color: _ink, letterSpacing: -0.8);
    final footerTextWidth = _measureTextWidth('GutGood', footerStyle);
    final footerWidth = footerTextWidth + footerHorizontalPadding * 2;
    final footerRect = RRect.fromRectAndRadius(Rect.fromLTWH(footerX, footerY, footerWidth, footerHeight), const Radius.circular(32));
    canvas.drawRRect(footerRect, Paint()..color = _lime);
    final footerPainter = _layoutText('GutGood', footerStyle, maxWidth: footerWidth - footerHorizontalPadding * 2);
    footerPainter.paint(canvas, Offset(footerX + footerHorizontalPadding, footerY + (footerHeight - footerPainter.height) / 2));
  }

  void _drawWeeklyBars(Canvas canvas) {
    const dayLabels = ['S', 'M', 'T', 'W', 'T', 'F', 'S'];
    const barWidth = 76.0;
    const chartTop = 760.0;
    const baseline = 1010.0;
    const gap = 48.0;
    const chartWidth = barWidth * 7 + gap * 6;
    const startX = (1080 - chartWidth) / 2;
    final todayIndex = DateTime.now().weekday % 7;

    for (var index = 0; index < dayLabels.length; index++) {
      final scoreValue = index < weeklyScores.length ? weeklyScores[index].clamp(0, 100).toDouble() : 0.0;
      final barHeight = scoreValue > 0 ? (scoreValue / 100 * (baseline - chartTop)).clamp(28.0, baseline - chartTop).toDouble() : 22.0;
      final x = startX + index * (barWidth + gap);
      final trackRect = Rect.fromLTWH(x, chartTop, barWidth, baseline - chartTop);
      final barRect = Rect.fromLTWH(x, baseline - barHeight, barWidth, barHeight);
      final isToday = index == todayIndex;

      canvas.drawRRect(RRect.fromRectAndRadius(trackRect, const Radius.circular(barWidth / 2)), Paint()..color = Colors.white.withValues(alpha: 0.1));

      final paintObject = isToday
          ? (Paint()..shader = ui.Gradient.linear(Offset(x, baseline - barHeight), Offset(x, baseline), [_lime, const Color(0xFF9EE612)], [0, 1]))
          : (Paint()..color = Colors.white.withValues(alpha: 0.3));

      canvas.drawRRect(RRect.fromRectAndRadius(barRect, const Radius.circular(barWidth / 2)), paintObject);
      _drawText(
        canvas,
        dayLabels[index],
        Offset(x + 20, baseline + 24),
        AppTextStyles.resolve(AppTextRole.caption, weight: AppTextWeight.bold).copyWith(fontSize: 25, color: isToday ? _lime : Colors.white.withValues(alpha: 0.76)),
      );
    }
  }

  void _drawText(Canvas canvas, String text, Offset offset, TextStyle style, {double maxWidth = 850}) {
    final _ = _layoutText(text, style, maxWidth: maxWidth)..paint(canvas, offset);
  }

  double _measureTextWidth(String text, TextStyle style, {double maxWidth = 850}) => _lineWidth(_layoutText(text, style, maxWidth: maxWidth));

  double _lineWidth(TextPainter painter) {
    final lines = painter.computeLineMetrics();
    return lines.isEmpty ? 0 : lines.first.width;
  }

  TextPainter _layoutText(String text, TextStyle style, {required double maxWidth}) => TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.ltr,
    maxLines: 1,
    ellipsis: '…',
  )..layout(maxWidth: maxWidth);
}
