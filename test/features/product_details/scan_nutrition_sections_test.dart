import 'package:flutter_test/flutter_test.dart';
import 'package:gutgood/app/theme/app_theme.dart';
import 'package:gutgood/core/models/models.dart';
import 'package:gutgood/core/utils/responsive.dart';
import 'package:gutgood/features/product_details/presentation/widgets/scan_result_widgets.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('photo analysis displays structured positives and concerns without macros', (tester) async {
    final scan = ScanResult(
      productName: 'Rice bowl',
      brand: '',
      score: 70,
      impactType: ImpactType.neutral,
      impact: '',
      createdAt: DateTime(2026),
      rawData: const {
        'insight': {
          'positives': [
            {'title': 'Vegetable variety', 'detail': 'Several vegetable toppings are visible.'},
          ],
          'concerns': [
            {'title': 'Sauce uncertainty', 'detail': 'The recipe and amount are unknown.'},
          ],
        },
      },
    );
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
    expect(find.text('Vegetable variety'), findsOneWidget);
    expect(find.text('Sauce uncertainty'), findsOneWidget);
  });

  test('missing nutrient values do not create positive or watch claims', () {
    final scan = ScanResult(productName: 'Unknown food', brand: '', score: 50, impactType: ImpactType.neutral, impact: '', nutrients: const NutrientData(), createdAt: DateTime(2026, 10, 7));

    expect(ScanWorkingSection.hasData(scan), isFalse);
    expect(ScanWatchSection.hasData(scan), isFalse);
  });
}
