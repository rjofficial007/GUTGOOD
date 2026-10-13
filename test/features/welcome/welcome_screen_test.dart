import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gutgood/core/constants/app_strings.dart';
import 'package:gutgood/core/di/di_instance.dart';
import 'package:gutgood/core/services/app_state_service.dart';
import 'package:gutgood/core/theme/app_color_scheme.dart';
import 'package:gutgood/core/utils/responsive.dart';
import 'package:gutgood/features/auth/presentation/providers/auth_provider.dart';
import 'package:gutgood/features/welcome/presentation/pages/welcome_screen.dart';
import 'package:mocktail/mocktail.dart';
import 'package:provider/provider.dart';

class _MockGutAuthNotifier extends Mock implements GutAuthNotifier {}

void main() {
  testWidgets(
    'welcome screen fits a compact viewport with larger text',
    (tester) async {
      tester.view.physicalSize = const Size(640, 1136);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(() async => sl.reset());

      final authNotifier = _MockGutAuthNotifier();
      when(() => authNotifier.isLoading).thenReturn(false);
      when(() => authNotifier.isAuthenticated).thenReturn(false);
      when(() => authNotifier.addListener(any())).thenReturn(null);
      when(() => authNotifier.removeListener(any())).thenReturn(null);
      sl.registerSingleton<AppStateService>(AppStateServiceImpl());

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(320, 568),
            textScaler: TextScaler.linear(1.5),
          ),
          child: MaterialApp(
            theme: ThemeData(extensions: const [AppColorScheme.light]),
            home: Builder(
              builder: (context) {
                Responsive.init(context);
                return ChangeNotifierProvider<GutAuthNotifier>.value(
                  value: authNotifier,
                  child: const WelcomeScreen(),
                );
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text(AppStrings.foodIsInformation), findsOneWidget);
      expect(find.text(AppStrings.getStarted), findsOneWidget);
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is RichText &&
              widget.text.toPlainText().contains(AppStrings.signIn),
        ),
        findsOneWidget,
      );
    },
  );
}
