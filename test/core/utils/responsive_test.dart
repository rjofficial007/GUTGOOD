import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gutgood/core/utils/responsive.dart';

Widget _initializeResponsive(BuildContext context) {
  Responsive.init(context);
  return const SizedBox.shrink();
}

void main() {
  Future<void> pumpResponsiveContext(WidgetTester tester) => tester.pumpWidget(
    const Directionality(
      textDirection: TextDirection.ltr,
      child: MediaQuery(
        data: MediaQueryData(size: Size(375, 667)),
        child: Builder(builder: _initializeResponsive),
      ),
    ),
  );

  testWidgets('iPhone geometry scaling is independent from point-size text', (
    tester,
  ) async {
    final previousPlatform = debugDefaultTargetPlatformOverride;
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = previousPlatform);

    await pumpResponsiveContext(tester);

    expect(Responsive.scaleText, closeTo(667 / 852, 0.001));
    expect(Responsive.sp(11), closeTo(11 * 667 / 852, 0.01));
    expect(Responsive.readableSp(8.5), 10);
    expect(Responsive.readableSp(12), 12);
    expect(Responsive.readableSp(16), 16);
    expect(Responsive.ensureReadableFontSize(9), 10);
    expect(Responsive.ensureReadableFontSize(12), 12);
    debugDefaultTargetPlatformOverride = previousPlatform;
  });

  testWidgets('ambient iOS text scaling remains available for semantic text', (
    tester,
  ) async {
    late double scaledBodySize;

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          size: Size(375, 667),
          textScaler: TextScaler.linear(1.6),
        ),
        child: Builder(
          builder: (context) {
            Responsive.init(context);
            scaledBodySize = MediaQuery.textScalerOf(context).scale(15);
            return const SizedBox.shrink();
          },
        ),
      ),
    );

    expect(Responsive.readableSp(15), 15);
    expect(scaledBodySize, closeTo(24.0, 0.01));
  });
}
