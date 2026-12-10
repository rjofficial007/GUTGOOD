import 'package:flutter_test/flutter_test.dart';
import 'package:gutgood/core/models/models.dart';
import 'package:gutgood/core/widgets/scan_result_inline_card.dart';

void main() {
  final now = DateTime(2026, 5, 1);

  group('ScanResultInlineCard / ScanResult tile visibility in chat', () {
    test('Title = "Meal Scan": Tile is strictly hidden', () {
      final scan = ScanResult(
        productName: 'Meal Scan',
        brand: '',
        category: 'food',
        score: 70,
        impactType: ImpactType.neutral,
        impact: 'Standard meal',
        createdAt: now,
      );

      expect(scan.shouldShowChatTile, isFalse);
      expect(ScanResultInlineCard.shouldShowTile(scan), isFalse);
    });

    test('Title = Specific Food Name (e.g. "Avocado Toast"): Tile is shown', () {
      final scan = ScanResult(
        productName: 'Avocado Toast',
        brand: '',
        category: 'food',
        score: 85,
        impactType: ImpactType.positive,
        impact: 'Healthy fats',
        createdAt: now,
      );

      expect(scan.shouldShowChatTile, isTrue);
      expect(ScanResultInlineCard.shouldShowTile(scan), isTrue);
    });

    test('Title = Label/Menu Scan (e.g. "Oats, Honey", "Menu Scan"): Tile is shown', () {
      final menuScan = ScanResult(
        productName: 'Menu Scan',
        brand: '',
        category: 'menu',
        source: 'menu',
        score: 0,
        impactType: ImpactType.neutral,
        impact: 'Menu analysis',
        createdAt: now,
      );

      final labelScan = ScanResult(
        productName: 'Oats, Honey',
        brand: '',
        category: 'label',
        source: 'label',
        score: 0,
        impactType: ImpactType.neutral,
        impact: 'Label audit',
        createdAt: now,
      );

      expect(menuScan.shouldShowChatTile, isTrue);
      expect(ScanResultInlineCard.shouldShowTile(menuScan), isTrue);

      expect(labelScan.shouldShowChatTile, isTrue);
      expect(ScanResultInlineCard.shouldShowTile(labelScan), isTrue);
    });
  });
}
