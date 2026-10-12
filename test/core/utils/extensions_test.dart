import 'package:flutter_test/flutter_test.dart';
import 'package:gutgood/core/utils/extensions.dart';

void main() {
  test('capitalizeFirst uppercases the first non-whitespace Unicode character only', () {
    expect('  citrus-based mocktail'.capitalizeFirst(), '  Citrus-based mocktail');
    expect('éclair'.capitalizeFirst(), 'Éclair');
    expect('   '.capitalizeFirst(), '   ');
  });
}
