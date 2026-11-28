import 'package:flutter_test/flutter_test.dart';
import 'package:gutgood/core/utils/responsive.dart';
import 'package:gutgood/core/widgets/gut_app_bar.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets('GutSliverAppBar shares its appearance and keeps scroll behavior on $platform', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(platform: platform),
          home: Builder(
            builder: (context) {
              Responsive.init(context);
              return const Scaffold(
                body: CustomScrollView(
                  slivers: [GutSliverAppBar(title: 'Detail', floating: true, pinned: true, snap: true, forceElevated: true)],
                ),
              );
            },
          ),
        ),
      );

      final appBar = tester.widget<SliverAppBar>(find.byType(SliverAppBar));
      expect(appBar.floating, isTrue);
      expect(appBar.pinned, isTrue);
      expect(appBar.snap, isTrue);
      expect(appBar.forceElevated, isTrue);
      expect(appBar.centerTitle, isFalse);
      expect(find.text('DETAIL'), findsWidgets);
    });
  }

  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets('GutAppBar uses the shared leading-title alignment on $platform', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(platform: platform),
          home: Builder(
            builder: (context) {
              Responsive.init(context);
              return const Scaffold(
                appBar: GutAppBar(title: 'Settings'),
                body: SizedBox.shrink(),
              );
            },
          ),
        ),
      );

      final appBar = tester.widget<AppBar>(find.byType(AppBar));
      expect(appBar.centerTitle, isFalse);
    });
  }
}
