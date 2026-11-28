import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:gutgood/core/constants/app_assets.dart';
import 'package:gutgood/core/constants/app_strings.dart';
import 'package:gutgood/core/theme/app_text_styles.dart';
import 'package:gutgood/features/insights/presentation/widgets/score_data_resolver.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

const _ink = Color(0xFF0B0B12);
const _blue = Color(0xFF4F6BFF);
const _lime = Color(0xFFC9FF3B);
const _muted = Color(0xFF727789);
const _panel = Color(0xFFFFFFFF);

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
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text(AppStrings.errorPrepareScoreImage)));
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
  final assetData = await rootBundle.load(AppAssets.appIcon);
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
    final canvasRect = Offset.zero & size;
    canvas
      ..drawRect(canvasRect, Paint()..shader = ui.Gradient.linear(Offset.zero, Offset(size.width, size.height), const [Color(0xFFF8F8FD), Color(0xFFEFF3FF), Color(0xFFF3F8F5)], const [0, 0.55, 1]))
      ..drawCircle(const Offset(1000, 160), 250, Paint()..shader = ui.Gradient.radial(const Offset(1000, 160), 250, const [Color(0x333E63FF), Color(0x003E63FF)], const [0, 1]))
      ..drawCircle(const Offset(85, 1240), 230, Paint()..shader = ui.Gradient.radial(const Offset(85, 1240), 230, const [Color(0x22B5EBD4), Color(0x00B5EBD4)], const [0, 1]));

    final cardRect = Rect.fromLTWH(42, 42, size.width - 84, size.height - 84);
    final card = RRect.fromRectAndRadius(cardRect, const Radius.circular(58));
    canvas
      ..drawShadow(Path()..addRRect(card), const Color(0x24121735), 28, true)
      ..drawRRect(card, Paint()..color = _panel)
      ..drawRRect(
        card,
        Paint()
          ..color = const Color(0xFFE9ECF5)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );

    _drawBrandHeader(canvas);
    _drawScoreRing(canvas);
    _drawWeeklyBars(canvas);
    _drawFooter(canvas);
  }

  void _drawBrandHeader(Canvas canvas) {
    const iconRect = Rect.fromLTWH(88, 82, 88, 88);
    final iconRadius = RRect.fromRectAndRadius(iconRect, const Radius.circular(24));
    canvas
      ..drawRRect(iconRadius, Paint()..color = _ink)
      ..save()
      ..clipRRect(iconRadius)
      ..drawImageRect(appIconImage, Rect.fromLTWH(0, 0, appIconImage.width.toDouble(), appIconImage.height.toDouble()), iconRect, Paint()..filterQuality = FilterQuality.high)
      ..restore();

    _drawText(canvas, AppStrings.appName, const Offset(202, 87), AppTextStyles.resolve(AppTextRole.titleLarge, weight: AppTextWeight.heavy).copyWith(fontSize: 43, color: _ink, height: 1.1));
    _drawText(
      canvas,
      AppStrings.visionTagline,
      const Offset(204, 143),
      AppTextStyles.resolve(AppTextRole.bodySmall, weight: AppTextWeight.medium).copyWith(fontSize: 23, color: _muted, height: 1.35),
      maxWidth: 760,
    );

    final badge = RRect.fromRectAndRadius(const Rect.fromLTWH(766, 91, 225, 54), const Radius.circular(27));
    canvas.drawRRect(badge, Paint()..color = const Color(0xFFF2F4FB));
    final badgeText = _layoutText(
      'ALL-TIME AVG',
      AppTextStyles.resolve(AppTextRole.caption, weight: AppTextWeight.bold, letterSpacing: 1.15).copyWith(fontSize: 17, color: const Color(0xFF59617A)),
      maxWidth: 200,
    );
    badgeText.paint(canvas, Offset(766 + (225 - _lineWidth(badgeText)) / 2, 108));

    canvas.drawLine(
      const Offset(88, 208),
      const Offset(992, 208),
      Paint()
        ..color = const Color(0xFFEDEFf5)
        ..strokeWidth = 2,
    );
    _drawCenteredText(
      canvas,
      'YOUR GUTGOOD SCORE',
      244,
      AppTextStyles.resolve(AppTextRole.caption, weight: AppTextWeight.bold, letterSpacing: 2.2).copyWith(fontSize: 22, color: const Color(0xFF7D8291)),
      maxWidth: 820,
    );
  }

  void _drawScoreRing(Canvas canvas) {
    const center = Offset(540, 630);
    const radius = 218.0;
    const strokeWidth = 28.0;
    const startAngle = -math.pi / 2;
    final progress = hasScore ? (score.clamp(0, 100) / 100).toDouble() : 0.0;
    final sweep = math.pi * 2 * progress;

    canvas
      ..drawCircle(center, radius + 31, Paint()..color = const Color(0xFFFAFBFF))
      ..drawCircle(
        center,
        radius + 31,
        Paint()
          ..color = const Color(0xFFEEF0F8)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    final ringRect = Rect.fromCircle(center: center, radius: radius);
    canvas.drawArc(
      ringRect,
      startAngle,
      math.pi * 2,
      false,
      Paint()
        ..color = const Color(0xFFEDEFF6)
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth,
    );

    if (sweep > 0) {
      final progressPaint = Paint()
        ..shader = ui.Gradient.linear(const Offset(330, 500), const Offset(760, 760), const [_blue, Color(0xFF35BFA2), Color(0xFF8BD94B)], const [0, 0.64, 1])
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(ringRect, startAngle, sweep, false, progressPaint);

      final endAngle = startAngle + sweep;
      final endPoint = Offset(center.dx + radius * math.cos(endAngle), center.dy + radius * math.sin(endAngle));
      canvas
        ..drawCircle(endPoint, 20, Paint()..color = Colors.white)
        ..drawCircle(endPoint, 12, Paint()..color = const Color(0xFF35BFA2));
    }

    _drawCenteredText(canvas, 'THIS WEEK', 493, AppTextStyles.resolve(AppTextRole.caption, weight: AppTextWeight.bold, letterSpacing: 1.8).copyWith(fontSize: 19, color: _muted), maxWidth: 500);

    final scoreText = hasScore ? '$score' : '—';
    final scoreSize = scoreText.length >= 3 ? 177.0 : 220.0;
    final scoreStyle = AppTextStyles.genzMetricScoreSecondary.copyWith(fontSize: scoreSize, height: 0.94, color: _ink, letterSpacing: 1.0, fontFeatures: const [ui.FontFeature.tabularFigures()]);
    final numberPainter = _layoutText(scoreText, scoreStyle, maxWidth: 440);
    final numberWidth = _lineWidth(numberPainter);
    final suffixPainter = hasScore ? _layoutText('/100', AppTextStyles.resolve(AppTextRole.titleSmall, weight: AppTextWeight.semibold).copyWith(fontSize: 37, color: _muted), maxWidth: 130) : null;
    final suffixWidth = suffixPainter == null ? 0.0 : _lineWidth(suffixPainter);
    final contentWidth = numberWidth + (suffixPainter == null ? 0 : 12 + suffixWidth);
    const scoreTop = 535.0;
    numberPainter.paint(canvas, Offset(center.dx - contentWidth / 2, scoreTop));

    if (suffixPainter != null) {
      final numberMetrics = numberPainter.computeLineMetrics().first;
      final suffixMetrics = suffixPainter.computeLineMetrics().first;
      suffixPainter.paint(canvas, Offset(center.dx - contentWidth / 2 + numberWidth + 12, scoreTop + numberMetrics.baseline - suffixMetrics.baseline));
    }

    _drawScoreTag(canvas);
  }

  void _drawScoreTag(Canvas canvas) {
    final tagText = hasScore ? tagResult.text : 'Starting baseline';
    final tagBackground = switch (hasScore ? tagResult.tone : GenzTone.lime) {
      GenzTone.ink => _ink,
      GenzTone.blue => const Color(0xFFEAF0FF),
      GenzTone.pink => const Color(0xFFFF5E8C),
      GenzTone.lilac => const Color(0xFFE7DFFF),
      _ => _lime,
    };
    final tagForeground = switch (hasScore ? tagResult.tone : GenzTone.lime) {
      GenzTone.ink => _lime,
      GenzTone.pink => Colors.white,
      _ => _ink,
    };
    final tagStyle = AppTextStyles.genzSticker.copyWith(fontSize: 23, color: tagForeground);
    final textWidth = _measureTextWidth(tagText, tagStyle, maxWidth: 540);
    final tagWidth = math.min(textWidth + 48, 590.0).toDouble();
    final tagRect = RRect.fromRectAndRadius(Rect.fromLTWH(540 - tagWidth / 2, 732, tagWidth, 60), const Radius.circular(20));
    canvas
      ..drawRRect(tagRect.shift(const Offset(0, 4)), Paint()..color = _ink.withValues(alpha: 0.09))
      ..drawRRect(tagRect, Paint()..color = tagBackground);
    if (hasScore && tagResult.tone == GenzTone.blue) {
      canvas.drawRRect(
        tagRect,
        Paint()
          ..color = const Color(0xFFD5DFFF)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }
    _drawCenteredText(canvas, tagText, 749, tagStyle, maxWidth: 540);
  }

  void _drawWeeklyBars(Canvas canvas) {
    const dayLabels = ['S', 'M', 'T', 'W', 'T', 'F', 'S'];
    const barWidth = 70.0;
    const chartTop = 985.0;
    const baseline = 1142.0;
    const gap = 44.0;
    const chartWidth = barWidth * 7 + gap * 6;
    const startX = (1080 - chartWidth) / 2;
    final todayIndex = DateTime.now().weekday % 7;

    _drawText(canvas, 'Your week at a glance', const Offset(92, 877), AppTextStyles.resolve(AppTextRole.titleSmall, weight: AppTextWeight.bold).copyWith(fontSize: 31, color: _ink), maxWidth: 640);
    _drawText(canvas, 'Daily GutGood Scores', const Offset(94, 918), AppTextStyles.resolve(AppTextRole.bodySmall, weight: AppTextWeight.medium).copyWith(fontSize: 22, color: _muted), maxWidth: 500);

    for (var index = 0; index < dayLabels.length; index++) {
      final scoreValue = index < weeklyScores.length ? weeklyScores[index].clamp(0, 100).toDouble() : 0.0;
      final barHeight = scoreValue > 0 ? (scoreValue / 100 * (baseline - chartTop)).clamp(8.0, baseline - chartTop).toDouble() : 0.0;
      final x = startX + index * (barWidth + gap);
      final trackRect = Rect.fromLTWH(x, chartTop, barWidth, baseline - chartTop);
      final barRect = Rect.fromLTWH(x, baseline - barHeight, barWidth, barHeight);
      final isToday = index == todayIndex;

      canvas.drawRRect(RRect.fromRectAndRadius(trackRect, const Radius.circular(barWidth / 2)), Paint()..color = const Color(0xFFF0F2F8));

      final paintObject = isToday
          ? (Paint()..shader = ui.Gradient.linear(Offset(x, baseline - barHeight), Offset(x, baseline), [_blue, const Color(0xFF35BFA2)], [0, 1]))
          : (Paint()..color = const Color(0xFFB8C4F5));

      if (barHeight > 0) canvas.drawRRect(RRect.fromRectAndRadius(barRect, const Radius.circular(barWidth / 2)), paintObject);
      _drawText(
        canvas,
        dayLabels[index],
        Offset(x + 27, baseline + 16),
        AppTextStyles.resolve(AppTextRole.caption, weight: isToday ? AppTextWeight.bold : AppTextWeight.medium).copyWith(fontSize: 22, color: isToday ? _blue : _muted),
      );
    }

    canvas.drawLine(
      const Offset(88, 1205),
      const Offset(992, 1205),
      Paint()
        ..color = const Color(0xFFEDEFf5)
        ..strokeWidth = 2,
    );
  }

  void _drawFooter(Canvas canvas) {
    _drawText(
      canvas,
      hasScore ? 'Small habits, seen over time.' : 'Log meals to establish your first score.',
      const Offset(92, 1231),
      AppTextStyles.resolve(AppTextRole.bodySmall, weight: AppTextWeight.semibold).copyWith(fontSize: 23, color: _muted),
      maxWidth: 890,
    );
  }

  void _drawCenteredText(Canvas canvas, String text, double top, TextStyle style, {required double maxWidth}) {
    final painter = _layoutText(text, style, maxWidth: maxWidth);
    painter.paint(canvas, Offset((1080 - _lineWidth(painter)) / 2, top));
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
