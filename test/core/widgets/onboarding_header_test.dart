import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gutgood/app/theme/app_theme.dart';
import 'package:gutgood/core/utils/responsive.dart';
import 'package:gutgood/core/widgets/onboarding_header.dart';

void main() {
  testWidgets('shows segmented onboarding progress and skip action', (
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

    expect(find.text('Skip'), findsOneWidget);
    expect(find.byType(AnimatedContainer), findsNWidgets(6));
    expect(find.textContaining('STEP'), findsNothing);
    expect(find.byType(LinearProgressIndicator), findsNothing);
  });
}
