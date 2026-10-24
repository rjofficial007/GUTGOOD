import 'package:flutter/cupertino.dart' as cupertino;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gutgood/app/theme/app_theme.dart';
import 'package:gutgood/core/theme/app_color_scheme.dart';
import 'package:gutgood/core/utils/responsive.dart';
import 'package:gutgood/features/onboarding/presentation/widgets/cycle_sync_onboarding_page.dart';

void main() {
  testWidgets(
    'enabled cycle phases stay reachable in a compact phone viewport',
    (tester) async {
      var selectedPhase = 'Luteal Phase';
      tester.view.physicalSize = const Size(393, 852);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Builder(
            builder: (context) {
              Responsive.init(context);
              return Scaffold(
                body: SizedBox(
                  height: 560,
                  child: CycleSyncOnboardingPage(
                    cycleSyncEnabled: true,
                    selectedCyclePhase: selectedPhase,
                    cyclePhases: const [
                      'Menstrual Phase',
                      'Follicular Phase',
                      'Ovulatory Phase',
                      'Luteal Phase',
                    ],
                    onToggleEnabled: (_) {},
                    onPhaseSelected: (phase) => selectedPhase = phase,
                  ),
                ),
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Menstrual Phase'), findsOneWidget);
      expect(find.text('Follicular Phase'), findsOneWidget);
      expect(find.text('Ovulatory Phase'), findsOneWidget);
      expect(find.text('Luteal Phase'), findsOneWidget);
      await tester.tap(find.text('Follicular Phase'));
      await tester.pumpAndSettle();
      expect(selectedPhase, 'Follicular Phase');
      expect(tester.takeException(), isNull);
    },
  );

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets('cycle-sync toggle uses Cupertino styling on $platform', (
      tester,
    ) async {
      var toggledValue = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme.copyWith(platform: platform),
          home: Builder(
            builder: (context) {
              Responsive.init(context);
              return Scaffold(
                body: CycleSyncOnboardingPage(
                  cycleSyncEnabled: false,
                  selectedCyclePhase: 'Follicular',
                  cyclePhases: const [
                    'Menstrual',
                    'Follicular',
                    'Ovulatory',
                    'Luteal',
                  ],
                  onToggleEnabled: (value) => toggledValue = value,
                  onPhaseSelected: (_) {},
                ),
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      final switchFinder = find.byType(cupertino.CupertinoSwitch);
      expect(switchFinder, findsOneWidget);
      expect(find.byType(Switch), findsNothing);
      expect(
        tester
            .getSize(find.byKey(const ValueKey('cycle-sync-switch-target')))
            .height,
        44,
      );

      final appColors = AppTheme.lightTheme.extension<AppColorScheme>()!;
      final switchControl = tester.widget<cupertino.CupertinoSwitch>(
        switchFinder,
      );
      expect(switchControl.thumbColor, appColors.cardBackground);
      expect(switchControl.activeTrackColor, appColors.textPrimary);
      expect(switchControl.inactiveThumbColor, appColors.cardBackground);
      expect(switchControl.inactiveTrackColor, appColors.border);

      await tester.tap(switchFinder);
      await tester.pumpAndSettle();
      expect(toggledValue, isTrue);
    });
  }
}
