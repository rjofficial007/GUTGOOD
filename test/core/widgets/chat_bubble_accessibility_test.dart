import 'dart:ui' show SemanticsAction;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:flutter_test/flutter_test.dart';
import 'package:gutgood/app/theme/app_theme.dart';
import 'package:gutgood/core/constants/app_strings.dart';
import 'package:gutgood/core/utils/responsive.dart';
import 'package:gutgood/core/widgets/chat/chat_bubble.dart';

void main() {
  testWidgets('iOS failed-message retry is a labeled 44pt button', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();

    final previousPlatform = debugDefaultTargetPlatformOverride;
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: MediaQuery(
          data: const MediaQueryData(size: Size(256, 667)),
          child: Builder(
            builder: (context) {
              Responsive.init(context);
              return Scaffold(
                body: SizedBox(
                  width: 256,
                  child: ChatBubble(
                    text: 'Message could not be sent',
                    isUser: true,
                    createdAt: DateTime(2026, 1, 1),
                    screenWidth: 256,
                    sendFailed: true,
                    onRetry: _noop,
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );

    final retryText = find.text(AppStrings.tapToRetry);
    final retryButton = find
        .ancestor(of: retryText, matching: find.byType(GestureDetector))
        .first;
    expect(retryText, findsOneWidget);
    expect(tester.getSize(retryButton).width, greaterThanOrEqualTo(44));
    expect(tester.getSize(retryButton).height, greaterThanOrEqualTo(44));

    final retrySemantics = tester.getSemantics(
      find.bySemanticsLabel(AppStrings.tapToRetry),
    );
    expect(retrySemantics.flagsCollection.isButton, isTrue);
    expect(
      retrySemantics.getSemanticsData().hasAction(SemanticsAction.tap),
      isTrue,
    );
    semantics.dispose();
    debugDefaultTargetPlatformOverride = previousPlatform;
  });

  testWidgets('assistant message exposes a screen-reader copy action', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: MediaQuery(
          data: const MediaQueryData(size: Size(320, 640)),
          child: Builder(
            builder: (context) {
              Responsive.init(context);
              return Scaffold(
                body: SizedBox(
                  width: 320,
                  child: ChatBubble(
                    text: 'A clear answer',
                    isUser: false,
                    createdAt: DateTime(2026, 1, 1),
                    screenWidth: 320,
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );

    final messageSemantics = tester.getSemantics(
      find.bySemanticsLabel(RegExp('Message: A clear answer')),
    );
    expect(
      messageSemantics,
      matchesSemantics(
        hasLongPressAction: true,
        customActions: [
          const CustomSemanticsAction(label: AppStrings.copyMessage),
        ],
      ),
    );
    semantics.dispose();
  });

  testWidgets('loading bubble names scan work and advances its status', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: MediaQuery(
          data: const MediaQueryData(size: Size(320, 640)),
          child: Builder(
            builder: (context) {
              Responsive.init(context);
              return Scaffold(
                body: ChatBubble(
                  text: '',
                  isUser: false,
                  createdAt: DateTime(2026, 1, 1),
                  screenWidth: 320,
                  isLoading: true,
                  source: 'RESTAURANT_MENU',
                ),
              );
            },
          ),
        ),
      ),
    );

    expect(find.text('Reading the menu…'), findsOneWidget);
    expect(find.bySemanticsLabel('Reading the menu…'), findsOneWidget);

    await tester.pump(const Duration(seconds: 4));

    expect(find.text('Preparing recommendations…'), findsOneWidget);
    expect(find.bySemanticsLabel('Preparing recommendations…'), findsOneWidget);
    semantics.dispose();
  });
}

void _noop() {}
