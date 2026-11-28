import 'package:flutter_test/flutter_test.dart';
import 'package:gutgood/app/theme/app_theme.dart';
import 'package:gutgood/core/theme/app_palette.dart';
import 'package:gutgood/core/utils/responsive.dart';
import 'package:gutgood/core/widgets/gut_button.dart';
import 'package:gutgood/core/widgets/streak_celebration_overlay.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<void> pumpOverlay(
    WidgetTester tester, {
    required ThemeData theme,
    required Color expectedBackground,
    required Color expectedButton,
    required Size size,
    required VoidCallback onDismiss,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: Builder(
              builder: (context) => _ResponsiveHost(child: StreakCelebrationOverlay(streak: 1, bestStreak: 3, onDismiss: onDismiss)),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byWidgetPredicate((widget) => widget is ColoredBox && widget.color == expectedBackground), findsOneWidget);
    expect(tester.widget<GutButton>(find.byType(GutButton)).color, expectedButton);
    expect(tester.takeException(), isNull);
  }

  testWidgets('uses a black and white palette in the compact light layout', (tester) async {
    await pumpOverlay(tester, theme: AppTheme.lightTheme, expectedBackground: AppPalette.white, expectedButton: AppPalette.black, size: const Size(320, 568), onDismiss: () {});

    expect(find.text('YOUR MOMENTUM'), findsOneWidget);
    expect(find.text('THIS WEEK'), findsOneWidget);
    expect(find.text('LONGEST STREAK'), findsOneWidget);
    expect(find.text('3 days'), findsOneWidget);
  });

  testWidgets('uses the inverse monochrome palette in dark mode', (tester) async {
    await pumpOverlay(tester, theme: AppTheme.darkTheme, expectedBackground: AppPalette.black, expectedButton: AppPalette.white, size: const Size(390, 844), onDismiss: () {});
  });

  testWidgets('Continue dismisses the overlay', (tester) async {
    var dismissed = false;
    await pumpOverlay(tester, theme: AppTheme.lightTheme, expectedBackground: AppPalette.white, expectedButton: AppPalette.black, size: const Size(390, 844), onDismiss: () => dismissed = true);

    await tester.tap(find.byType(GutButton));
    expect(dismissed, isTrue);
  });
}

class _ResponsiveHost extends StatelessWidget {
  const _ResponsiveHost({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Builder(
    builder: (context) {
      // AppSizes uses the app's width and text scale helpers.
      Responsive.init(context);
      return child;
    },
  );
}
