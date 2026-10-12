import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gutgood/app/theme/app_theme.dart';
import 'package:gutgood/core/utils/accessibility_motion.dart';
import 'package:gutgood/core/utils/accessibility_motion_animate.dart';
import 'package:gutgood/core/utils/responsive.dart';
import 'package:gutgood/core/widgets/chat/thinking_indicator.dart';
import 'package:gutgood/core/widgets/dashboard_widgets.dart';
import 'package:gutgood/core/widgets/gut_button.dart';
import 'package:gutgood/features/chat/presentation/widgets/chat_components.dart';

void main() {
  testWidgets('implicit duration helper preserves motion when accessibility allows it', (tester) async {
    const normalDuration = Duration(milliseconds: 240);
    late Duration actualDuration;

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            actualDuration = AccessibilityMotion.duration(context, normalDuration);
            return const SizedBox.shrink();
          },
        ),
      ),
    );

    expect(actualDuration, normalDuration);
  });

  testWidgets('implicit duration helper removes motion when animations are disabled', (tester) async {
    late Duration actualDuration;

    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: Builder(
            builder: (context) {
              actualDuration = AccessibilityMotion.duration(
                context,
                const Duration(milliseconds: 240),
              );
              return const SizedBox.shrink();
            },
          ),
        ),
      ),
    );

    expect(actualDuration, Duration.zero);
  });

  testWidgets('implicit duration helper honors platform Reduce Motion', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(reduceMotion: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    late Duration actualDuration;

    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(disableAnimations: false),
          child: Builder(
            builder: (context) {
              actualDuration = AccessibilityMotion.duration(
                context,
                const Duration(milliseconds: 240),
              );
              return const SizedBox.shrink();
            },
          ),
        ),
      ),
    );

    expect(actualDuration, Duration.zero);
  });

  testWidgets('Material route transitions snap to the child when animations are disabled', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(reduceMotion: false);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);

    final route = MaterialPageRoute<void>(builder: (_) => const SizedBox.shrink());
    const child = SizedBox(key: ValueKey('route-child'));
    late Widget result;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme.copyWith(platform: TargetPlatform.iOS),
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(375, 667),
            disableAnimations: true,
          ),
          child: Builder(
            builder: (context) => result = Theme.of(context).pageTransitionsTheme.buildTransitions<void>(
                route,
                context,
                const AlwaysStoppedAnimation<double>(0.5),
                const AlwaysStoppedAnimation<double>(0.0),
                child,
              ),
          ),
        ),
      ),
    );

    expect(result, same(child));
  });

  testWidgets('Material route transitions retain the Android builder when motion is allowed', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(reduceMotion: false);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);

    final route = MaterialPageRoute<void>(builder: (_) => const SizedBox.shrink());
    const child = SizedBox(key: ValueKey('route-child'));
    late Widget result;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme.copyWith(platform: TargetPlatform.android),
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(375, 667),
            disableAnimations: false,
          ),
          child: Builder(
            builder: (context) => result = Theme.of(context).pageTransitionsTheme.buildTransitions<void>(
                route,
                context,
                const AlwaysStoppedAnimation<double>(0.5),
                const AlwaysStoppedAnimation<double>(0.0),
                child,
              ),
          ),
        ),
      ),
    );

    expect(result, isNot(same(child)));
  });

  testWidgets('GutButton keeps its Android transition when motion is allowed', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(reduceMotion: false);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme.copyWith(platform: TargetPlatform.android),
        home: MediaQuery(
          data: const MediaQueryData(disableAnimations: false),
          child: Builder(
            builder: (context) {
              Responsive.init(context);
              return const Scaffold(body: GutButton(label: 'Submit'));
            },
          ),
        ),
      ),
    );

    final button = tester.widget<AnimatedContainer>(find.byType(AnimatedContainer));
    expect(button.duration, const Duration(milliseconds: 200));
  });

  testWidgets('GutButton snaps its implicit transition when animations are disabled', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(reduceMotion: false);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme.copyWith(platform: TargetPlatform.android),
        home: MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: Builder(
            builder: (context) {
              Responsive.init(context);
              return const Scaffold(body: GutButton(label: 'Submit'));
            },
          ),
        ),
      ),
    );

    final button = tester.widget<AnimatedContainer>(find.byType(AnimatedContainer));
    expect(button.duration, Duration.zero);
  });

  testWidgets('chat item appears without entrance motion when animations are disabled', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: true),
          child: Scaffold(
            body: AnimatedChatItem(child: Text('Assistant reply')),
          ),
        ),
      ),
    );

    final opacity = tester.widget<AnimatedOpacity>(find.byType(AnimatedOpacity));
    final slide = tester.widget<AnimatedSlide>(find.byType(AnimatedSlide));
    expect(opacity.opacity, 1.0);
    expect(opacity.duration, Duration.zero);
    expect(slide.offset, Offset.zero);
    expect(slide.duration, Duration.zero);
  });

  testWidgets('dashboard entrance is immediately visible when animations are disabled', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: true),
          child: DashboardEntrance(
            delay: 10000,
            child: Text('Dashboard content'),
          ),
        ),
      ),
    );

    final fade = tester.widget<FadeTransition>(find.byType(FadeTransition));
    expect(fade.opacity.value, 1.0);
    expect(find.text('Dashboard content'), findsOneWidget);
  });

  testWidgets('flutter_animate effects start at their final state when motion is reduced', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: Builder(
            builder: (context) => const Text('Accessible content')
                .animateRespectingAccessibility(context)
                .fadeIn(),
          ),
        ),
      ),
    );

    expect(tester.widget<Animate>(find.byType(Animate)).value, 1.0);
  });

  testWidgets('platform Reduce Motion also skips entrance effects', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(reduceMotion: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);

    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(disableAnimations: false),
          child: Builder(
            builder: (context) => const Text('Reduce Motion content')
                .animateRespectingAccessibility(context)
                .fadeIn(),
          ),
        ),
      ),
    );

    expect(tester.widget<Animate>(find.byType(Animate)).value, 1.0);
  });

  testWidgets('thinking indicator does not tick when animations are disabled', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: const MediaQuery(
          data: MediaQueryData(disableAnimations: true),
          child: ThinkingIndicator(),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 2));

    expect(tester.binding.transientCallbackCount, 0);
  });
}
