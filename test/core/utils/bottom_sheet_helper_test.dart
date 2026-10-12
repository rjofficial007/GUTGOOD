import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gutgood/core/utils/bottom_sheet_helper.dart';

void main() {
  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets('adaptive sheet returns its result on $platform', (tester) async {
      int? result;

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(platform: platform),
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () async {
                  result = await BottomSheetHelper.showAdaptiveModalSheet<int>(
                    context: context,
                    builder: (sheetContext) => Center(
                      child: TextButton(
                        onPressed: () => Navigator.of(sheetContext).pop(23),
                        child: const Text('Finish'),
                      ),
                    ),
                  );
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(find.text('Finish'), findsOneWidget);

      await tester.tap(find.text('Finish'));
      await tester.pumpAndSettle();
      expect(result, 23);
    });
  }
}
