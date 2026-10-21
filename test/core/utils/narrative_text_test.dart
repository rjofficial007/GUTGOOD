import 'package:flutter_test/flutter_test.dart';
import 'package:gutgood/core/utils/narrative_text.dart';

void main() {
  test('removes an unsupported model rating line from score-free responses', () {
    final text = NarrativeText.withoutRating(
      '**A balanced lunch!**\n\n**GutGood Rating: 0/100**\n\nThis meal has fiber.',
    );

    expect(text, contains('A balanced lunch'));
    expect(text, contains('This meal has fiber'));
    expect(text, isNot(contains('GutGood Rating')));
  });

  test(
    'bolds the scan greeting and rating when model Markdown emphasis is missing',
    () {
      final text = NarrativeText.emphasizeScanLead(
        'What a colorful pizza! 🍕\n\nGutGood Rating: 50/100\n\nDetails follow.',
      );

      expect(text, contains('**What a colorful pizza! 🍕**'));
      expect(text, contains('**GutGood Rating: 50/100**'));
    },
  );

  test(
    'replaces a model rating with the final engine rating instead of duplicating it',
    () {
      final text = NarrativeText.injectRating(
        '**A balanced lunch!**\n\n**GutGood Rating: 42/100**\n\nThe meal includes protein and fiber.',
        78,
      );

      expect(text, contains('**GutGood Rating: 78/100'));
      expect(text, isNot(contains('42/100')));
      expect(RegExp('GutGood Rating:').allMatches(text), hasLength(1));
      expect(
        text.indexOf('GutGood Rating:'),
        greaterThan(text.indexOf('A balanced lunch!')),
      );
    },
  );

  test('keeps the identification lead unbolded and bolds only the food list', () {
    final text = NarrativeText.injectRating(
      '**A colorful pizza!**\n\n**I’m seeing Corn + Bell Peppers + Onions.**\n\n**GutGood Rating: 75/100**',
      75,
    );

    expect(text, contains('I’m seeing **Corn + Bell Peppers + Onions.**'));
    expect(text, isNot(contains('**I’m seeing')));
  });
}
