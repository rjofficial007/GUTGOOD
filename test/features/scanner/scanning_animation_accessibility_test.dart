import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gutgood/app/theme/app_theme.dart';
import 'package:gutgood/core/constants/app_strings.dart';
import 'package:gutgood/core/models/scans/scanner_mode.dart';
import 'package:gutgood/core/utils/responsive.dart';
import 'package:gutgood/features/scanner/presentation/pages/scanning_animation_screen.dart';
import 'package:gutgood/features/scanner/presentation/widgets/scanner_overlay.dart';

void main() {
  testWidgets('scanner animation stays static when animations are disabled', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: MediaQuery(
          data: const MediaQueryData(size: Size(400, 800), disableAnimations: true),
          child: Builder(
            builder: (context) {
              Responsive.init(context);
              return const ScanningAnimationScreen();
            },
          ),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 2));

    expect(find.text(AppStrings.loadingInitializingVision), findsOneWidget);
    expect(find.text('0%'), findsNothing);
  });

  testWidgets('scanner overlay keeps its guidance and scan beam static when motion is reduced', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(size: Size(400, 800), disableAnimations: true),
          child: Builder(
            builder: (context) {
              Responsive.init(context);
              return const SizedBox.expand(
                child: ScannerOverlay(
                  mode: ScannerMode.barcode,
                  state: ScanningState.scanning,
                ),
              );
            },
          ),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 2));

    expect(tester.binding.transientCallbackCount, 0);
    expect(
      tester.widgetList<AnimatedSwitcher>(find.byType(AnimatedSwitcher)).every(
        (switcher) => switcher.duration == Duration.zero,
      ),
      isTrue,
    );
  });
}
