import 'package:flutter_test/flutter_test.dart';
import 'package:gutgood/app/theme/app_theme.dart';
import 'package:gutgood/core/models/models.dart';
import 'package:gutgood/core/utils/responsive.dart';
import 'package:gutgood/features/product_details/presentation/widgets/scan_result_widgets.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('photo analysis displays structured positives and concerns without macros', (tester) async {
    final scan = ScanResult.fromMap(const {
      'productName': 'Rice bowl',
      'brand': '',
      'score': 70,
      'impactType': 'neutral',
      'impact': '',
      'createdAt': '2026-01-01T00:00:00.000Z',
      'insight': {
        'positives': [
          {'title': 'Vegetable variety', 'detail': 'Several vegetable toppings are visible.'},
        ],
        'concerns': [
          {'title': 'Sauce uncertainty', 'detail': 'The recipe and amount are unknown.'},
        ],
      },
    });
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Builder(
          builder: (context) {
            Responsive.init(context);
            return Scaffold(
              body: SingleChildScrollView(
                child: Column(
                  children: [
                    ScanWorkingSection(scanData: scan),
                    ScanWatchSection(scanData: scan),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Vegetable variety'), findsOneWidget);
    expect(find.text('Sauce uncertainty'), findsOneWidget);
  });

  test('missing nutrient values do not create positive or watch claims', () {
    final scan = ScanResult(productName: 'Unknown food', brand: '', score: 50, impactType: ImpactType.neutral, impact: '', nutrients: const NutrientData(), createdAt: DateTime(2026, 10, 7));

    expect(ScanWorkingSection.hasData(scan), isFalse);
    expect(ScanWatchSection.hasData(scan), isFalse);
  });

  testWidgets('NOVA 1 scan with ImpactType.negative keeps full 30/30 additive credit in Why this score', (tester) async {
    final scan = ScanResult(
      productName: 'Boiled Eggs',
      brand: '',
      category: 'meal',
      score: 88,
      novaGroup: '1',
      impactType: ImpactType.negative,
      impact: 'Nutritious whole food, though eggs match your active sensitivity.',
      createdAt: DateTime(2026),
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Builder(
          builder: (context) {
            Responsive.init(context);
            return Scaffold(
              body: SingleChildScrollView(child: ScanScoreSection(scanData: scan)),
            );
          },
        ),
      ),
    );

    await tester.tap(find.text('Why this score'));
    await tester.pumpAndSettle();

    expect(find.text('no high-risk additives • 30/30 pts'), findsOneWidget);
    expect(find.text('standard ingredients • 15/30 pts'), findsNothing);
  });
}
