import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gutgood/app/theme/app_theme.dart';
import 'package:gutgood/core/utils/responsive.dart';
import 'package:gutgood/core/widgets/onboarding_header.dart';

void main() {
  testWidgets('shows a labeled step and matching progress value', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Builder(
          builder: (context) {
            Responsive.init(context);
            return Scaffold(
              body: OnboardingHeader(
                currentStep: 2,
                totalSteps: 6,
                onBack: () {},
                onSkip: () {},
              ),
            );
          },
        ),
      ),
    );

    expect(find.text('STEP 3 OF 6'), findsOneWidget);
    expect(find.text('Skip'), findsOneWidget);
    expect(
      tester
          .widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator))
          .value,
      0.5,
    );
  });
}
