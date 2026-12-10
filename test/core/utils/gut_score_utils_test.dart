import 'package:flutter_test/flutter_test.dart';
import 'package:gutgood/core/utils/gut_score_utils.dart';

void main() {
  group('GutScoreBand', () {
    test('maps scores correctly to bands according to recommended scale', () {
      expect(GutScoreBand.fromScore(100), GutScoreBand.excellent);
      expect(GutScoreBand.fromScore(80), GutScoreBand.excellent);
      expect(GutScoreBand.fromScore(79), GutScoreBand.good);
      expect(GutScoreBand.fromScore(60), GutScoreBand.good);
      expect(GutScoreBand.fromScore(59), GutScoreBand.moderate);
      expect(GutScoreBand.fromScore(50), GutScoreBand.moderate);
      expect(GutScoreBand.fromScore(49), GutScoreBand.limited);
      expect(GutScoreBand.fromScore(25), GutScoreBand.limited);
      expect(GutScoreBand.fromScore(24), GutScoreBand.veryLimited);
      expect(GutScoreBand.fromScore(0), GutScoreBand.veryLimited);
    });

    test('getStatus returns correct label for score', () {
      expect(GutScoreUtils.getStatus(85), 'Excellent');
      expect(GutScoreUtils.getStatus(65), 'Good');
      expect(GutScoreUtils.getStatus(55), 'Moderate');
      expect(GutScoreUtils.getStatus(35), 'Limited');
      expect(GutScoreUtils.getStatus(15), 'Very limited');
    });
  });
}
