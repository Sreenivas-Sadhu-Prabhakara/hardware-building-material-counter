import 'package:flutter_test/flutter_test.dart';
import 'package:hardware_counter/domain/money.dart';

/// Mislead-risk: a typed number silently turns into a different one — a stray
/// comma read as thousands, a decimal comma read as grouping, a long fraction
/// rounded away. These make the rate or quantity wrong with no word.
void main() {
  group('parsePaise reads plain and well-grouped numbers', () {
    test('plain integer and decimals', () {
      expect(parsePaise('1200').value, 120000);
      expect(parsePaise('200.5').value, 20050);
      expect(parsePaise('200.50').value, 20050);
      expect(parsePaise('0').value, 0);
    });

    test('Indian grouping 1,00,000', () {
      expect(parsePaise('1,00,000').value, 10000000);
      expect(parsePaise('12,34,567').value, 123456700);
    });

    test('international grouping 100,000', () {
      expect(parsePaise('100,000').value, 10000000);
      expect(parsePaise('1,234,567').value, 123456700);
    });
  });

  group('parsePaise refuses a comma that is not a thousands separator', () {
    // The 28 Dec 2026 reviewer trap, verbatim: 1,5 -> 15, 80,50 -> 8050.
    for (final bad in <String>['1,5', '1,00,00', '80,50', '1,2,3', ',100', '100,']) {
      test('"$bad" is refused, not reinterpreted', () {
        final r = parsePaise(bad);
        expect(r.ok, isFalse, reason: '$bad should not parse');
        expect(r.error, contains(bad));
      });
    }

    test('a decimal comma is refused', () {
      expect(parsePaise('80,50').ok, isFalse);
    });

    test('more than two decimal places is refused', () {
      final r = parsePaise('10.555');
      expect(r.ok, isFalse);
      expect(r.error, contains('decimal'));
    });

    test('more than one decimal point is refused', () {
      expect(parsePaise('2.0.0').ok, isFalse);
    });

    test('an empty field is refused', () {
      expect(parsePaise('   ').ok, isFalse);
    });
  });

  group('round-trip: what the tool writes reads back the same', () {
    // The tool pre-fills edit forms with minorToInputString; that string must
    // parse back to the identical value, or a pre-filled figure could never
    // be saved.
    for (final minor in <int>[0, 5, 1500, 1500000, 20050, 99, 100000000000]) {
      test('$minor survives a write then a read', () {
        final text = minorToInputString(minor);
        final back = parsePaise(text);
        expect(back.ok, isTrue, reason: 'pre-fill "$text" must parse');
        expect(back.value, minor);
      });
    }
  });

  group('formatting', () {
    test('whole amounts show no paise, fractions show two places', () {
      expect(formatMoney(120000, Currency.inr), '₹1,200');
      expect(formatMoney(20050, Currency.inr), '₹200.50');
      expect(formatMoney(20050, Currency.php), '₱200.50');
      expect(formatMoney(-5000, Currency.inr), '-₹50');
    });

    test('Indian and western grouping differ', () {
      expect(formatMoney(10000000, Currency.inr), '₹1,00,000');
      expect(formatMoney(10000000, Currency.php), '₱100,000');
    });
  });
}
