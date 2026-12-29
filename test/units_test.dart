import 'package:flutter_test/flutter_test.dart';
import 'package:hardware_counter/domain/units.dart';

/// Mislead-risk: a quantity entered in the wrong shape — a fraction of a
/// piece, a zero, a decimal where the unit is whole — bills the wrong amount
/// or a free line.
void main() {
  test('fractional units accept decimals to three places', () {
    expect(parseQuantity('2.25', Unit.kg).value, 2250);
    expect(parseQuantity('3.5', Unit.metre).value, 3500);
    expect(parseQuantity('0.125', Unit.kg).value, 125);
  });

  test('whole units refuse a fraction instead of rounding it away', () {
    final r = parseQuantity('2.5', Unit.piece);
    expect(r.ok, isFalse);
    expect(r.error, contains('whole'));
    expect(parseQuantity('2.5', Unit.bundle).ok, isFalse);
    expect(parseQuantity('7', Unit.piece).value, 7000);
    expect(parseQuantity('4', Unit.bundle).value, 4000);
  });

  test('zero and a missing quantity are refused', () {
    expect(parseQuantity('0', Unit.kg).ok, isFalse);
    expect(parseQuantity('0.000', Unit.kg).ok, isFalse);
    expect(parseQuantity('', Unit.kg).ok, isFalse);
  });

  test('a comma must be a real grouping here too', () {
    expect(parseQuantity('1,000', Unit.piece).value, 1000000);
    expect(parseQuantity('1,00,000', Unit.piece).value, 100000000);
    expect(parseQuantity('1,5', Unit.piece).ok, isFalse);
  });

  test('round-trip through the edit field', () {
    for (final milli in <int>[7000, 2250, 3500, 125, 1000000]) {
      final text = milliToInputString(milli);
      final back = parseQuantity(text, Unit.kg);
      expect(back.ok, isTrue, reason: 'pre-fill "$text"');
      expect(back.value, milli);
    }
  });

  test('display shows the unit and drops trailing fraction zeros', () {
    expect(formatQuantity(7000, Unit.piece), '7 pcs');
    expect(formatQuantity(1000, Unit.piece), '1 pc');
    expect(formatQuantity(2250, Unit.kg), '2.25 kg');
    expect(formatQuantity(3500, Unit.metre), '3.5 m');
    expect(formatQuantity(1000, Unit.bundle), '1 bundle');
    expect(formatQuantity(4000, Unit.bundle), '4 bundles');
  });
}
