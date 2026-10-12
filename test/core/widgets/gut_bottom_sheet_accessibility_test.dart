import 'dart:ui' show SemanticsAction;

import 'package:flutter/cupertino.dart' as cupertino;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gutgood/app/theme/app_theme.dart';
import 'package:gutgood/core/constants/app_strings.dart';
import 'package:gutgood/core/utils/responsive.dart';
import 'package:gutgood/core/widgets/gut_bottom_sheet.dart';

void main() {
  Widget host(Widget child) => MaterialApp(
    theme: AppTheme.lightTheme,
    home: Builder(
      builder: (context) {
        Responsive.init(context);
        return Scaffold(body: Center(child: child));
      },
    ),
  );

  testWidgets('iOS sheet close control is an accessible 44pt button', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    addTearDown(semantics.dispose);

    final previousPlatform = debugDefaultTargetPlatformOverride;
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = previousPlatform);

    await tester.pumpWidget(host(const GutSheetHeader(title: 'Details')));

    final closeButton = find.byType(cupertino.CupertinoButton);
    expect(closeButton, findsOneWidget);
    expect(tester.getSize(closeButton).width, 44);
    expect(tester.getSize(closeButton).height, 44);

    final closeSemantics = tester.getSemantics(
      find.bySemanticsLabel(AppStrings.close),
    );
    expect(closeSemantics.flagsCollection.isButton, isTrue);
    expect(closeSemantics.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
  });

  testWidgets('Android sheet close control uses the shared 44pt button', (
    tester,
  ) async {
    final previousPlatform = debugDefaultTargetPlatformOverride;
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = previousPlatform);

    await tester.pumpWidget(host(const GutSheetHeader(title: 'Details')));

    final closeButton = find.byType(cupertino.CupertinoButton);
    expect(closeButton, findsOneWidget);
    expect(tester.getSize(closeButton).width, 44);
    expect(tester.getSize(closeButton).height, 44);
  });
}
