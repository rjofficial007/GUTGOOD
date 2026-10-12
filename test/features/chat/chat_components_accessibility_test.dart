import 'dart:ui' show SemanticsAction;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gutgood/app/theme/app_theme.dart';
import 'package:gutgood/core/utils/responsive.dart';
import 'package:gutgood/features/chat/presentation/widgets/chat_components.dart';

void main() {
  testWidgets('chat composer controls expose labeled semantic tap actions', (tester) async {
    final semantics = tester.ensureSemantics();
    addTearDown(semantics.dispose);
    var suggestionActivations = 0;
    var attachmentActivations = 0;
    var sendActivations = 0;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: MediaQuery(
          data: const MediaQueryData(size: Size(375, 667)),
          child: Builder(
            builder: (context) {
              Responsive.init(context);
              return Scaffold(
                body: Wrap(
                  children: [
                    ChatSuggestionChip(
                      label: 'Show ideas',
                      onTap: () => suggestionActivations++,
                    ),
                    ComposerIconButton(
                      icon: Icons.attach_file,
                      label: 'Add attachment',
                      onTap: () => attachmentActivations++,
                    ),
                    ComposerActionCircle(
                      label: 'Send message',
                      icon: const Icon(Icons.send),
                      onTap: () => sendActivations++,
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );

    for (final label in ['Show ideas', 'Add attachment', 'Send message']) {
      final button = tester.getSemantics(find.bySemanticsLabel(label));
      expect(button.flagsCollection.isButton, isTrue);
      expect(button.flagsCollection.isEnabled.toBoolOrNull(), isTrue);
      expect(button.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
    }

    await tester.tap(find.byType(ChatSuggestionChip));
    await tester.tap(find.byType(ComposerIconButton));
    await tester.tap(find.byType(ComposerActionCircle));
    await tester.pump();

    expect(suggestionActivations, 1);
    expect(attachmentActivations, 1);
    expect(sendActivations, 1);
  });

  testWidgets('disabled composer action has no semantic tap action', (tester) async {
    final semantics = tester.ensureSemantics();
    addTearDown(semantics.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: const Scaffold(
          body: ComposerActionCircle(
            label: 'Loading',
            enabled: false,
            child: CircularProgressIndicator(),
          ),
        ),
      ),
    );

    final button = tester.getSemantics(find.bySemanticsLabel('Loading'));
    expect(button.flagsCollection.isButton, isTrue);
    expect(button.flagsCollection.isEnabled.toBoolOrNull(), isFalse);
    expect(button.getSemanticsData().hasAction(SemanticsAction.tap), isFalse);
  });
}
