import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gutgood/app/theme/app_theme.dart';
import 'package:gutgood/core/data/additive_concern_db.dart';
import 'package:gutgood/core/utils/responsive.dart';
import 'package:gutgood/features/product_details/presentation/pages/additive_detail_screen.dart';

void main() {
  testWidgets(
    'iOS related additive rows meet the 44pt target on a compact viewport',
    (tester) async {
      final previousPlatform = debugDefaultTargetPlatformOverride;
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = previousPlatform);

      final concern = AdditiveConcernDb.resolve('E621');
      final related = AdditiveConcernDb.relatedTo(concern);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: MediaQuery(
            data: const MediaQueryData(size: Size(320, 568)),
            child: Builder(
              builder: (context) {
                Responsive.init(context);
                return Center(
                  child: SizedBox(
                    width: 320,
                    height: 568,
                    child: AdditiveDetailScreen(concern: concern),
                  ),
                );
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(related, isNotEmpty);
      final relatedRow = find
          .ancestor(
            of: find.text(related.first.displayTitle),
            matching: find.byType(InkWell),
          )
          .first;
      expect(tester.getSize(relatedRow).height, greaterThanOrEqualTo(44));
    },
  );
}
