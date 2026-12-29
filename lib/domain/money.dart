/// Money handling for the counter biller.
///
/// Every amount in this app is a whole number of **minor units** held in an
/// `int` — paise for Indian rupees, centavos for Philippine pesos. A rate is
/// paise (or centavos) per one whole selling unit. Integers are used instead
/// of `double` so that a bill of many mixed-unit lines, each a rate multiplied
/// by a fractional quantity, can never drift by a fraction of a paise.
///
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

/// How a currency groups the digits to the left of the decimal point.
enum DigitGrouping {
  /// Last three digits, then groups of two: `12,34,567`.
  indian,

  /// Groups of three: `1,234,567`.
  western,
}

/// The two currencies this app supports. Both have 100 minor units.
enum Currency {
  inr('INR', '₹', DigitGrouping.indian),
  php('PHP', '₱', DigitGrouping.western);

  const Currency(this.code, this.symbol, this.grouping);

  final String code;
  final String symbol;
  final DigitGrouping grouping;

  static const int minorUnitsPerMajor = 100;

  static Currency fromCode(String? code) {
    for (final c in Currency.values) {
      if (c.code == code) return c;
    }
    return Currency.inr;
  }
}

/// The result of reading a number a person typed: either a value or a message
/// that names what was wrong. Kept as one type so every field in the UI
/// reports a parse failure the same way instead of silently guessing.
class NumberParse {
  const NumberParse._(this.value, this.error);

  /// A successfully read value (paise, or milli-units for a quantity).
  const NumberParse.ok(int value) : this._(value, null);

  /// A refusal, with a short message for the person who typed it.
  const NumberParse.fail(String error) : this._(null, error);

  final int? value;
  final String? error;

  bool get ok => error == null;
}

/// Groups [digits] (a string of `0`-`9` only) according to [grouping].
String groupDigits(String digits, DigitGrouping grouping) {
  if (digits.length <= 3) return digits;
  switch (grouping) {
    case DigitGrouping.western:
      return _groupFromRight(digits, 3);
    case DigitGrouping.indian:
      final last3 = digits.substring(digits.length - 3);
      final rest = digits.substring(0, digits.length - 3);
      return '${_groupFromRight(rest, 2)},$last3';
  }
}

String _groupFromRight(String digits, int size) {
  final out = <String>[];
  var end = digits.length;
  while (end > size) {
    out.insert(0, digits.substring(end - size, end));
    end -= size;
  }
  out.insert(0, digits.substring(0, end));
  return out.join(',');
}

/// Formats [minor] minor units for display, e.g. `₹1,200` or `₱200.50`.
///
/// The fractional part is shown only when non-zero. A negative amount (a
/// refund line) keeps its minus sign.
String formatMoney(int minor, Currency currency, {bool withSymbol = true}) {
  final negative = minor < 0;
  final abs = negative ? -minor : minor;
  final major = abs ~/ Currency.minorUnitsPerMajor;
  final frac = abs % Currency.minorUnitsPerMajor;
  final body = StringBuffer()
    ..write(groupDigits(major.toString(), currency.grouping));
  if (frac != 0) {
    body.write('.');
    body.write(frac.toString().padLeft(2, '0'));
  }
  final symbol = withSymbol ? currency.symbol : '';
  return '${negative ? '-' : ''}$symbol$body';
}

/// Renders [minor] for a text field the shopkeeper is about to edit: `200`
/// when whole, `200.50` when not. No symbol and no grouping, so whatever
/// comes back out of the field reads straight back through [parsePaise].
String minorToInputString(int minor) {
  final negative = minor < 0;
  final abs = negative ? -minor : minor;
  final major = abs ~/ Currency.minorUnitsPerMajor;
  final frac = abs % Currency.minorUnitsPerMajor;
  final body =
      frac == 0 ? '$major' : '$major.${frac.toString().padLeft(2, '0')}';
  return '${negative ? '-' : ''}$body';
}

/// Renders [minor] as a plain decimal string such as `200.00`, for the CSV
/// export where a spreadsheet must read it back as a number.
String minorToDecimalString(int minor) {
  final negative = minor < 0;
  final abs = negative ? -minor : minor;
  final major = abs ~/ Currency.minorUnitsPerMajor;
  final frac = (abs % Currency.minorUnitsPerMajor).toString().padLeft(2, '0');
  return '${negative ? '-' : ''}$major.$frac';
}

/// The largest amount a single rate or line may hold, in minor units:
/// ₹/₱ 1,00,00,00,000. Anything larger is a slipped finger, not a counter
/// sale, and the cap keeps a long digit run from overflowing an `int` when it
/// is multiplied up by a quantity.
const int maxAmountMinor = 100000000000;

/// Reads a money amount a person typed and returns it in minor units.
///
/// Accepts a plain integer (`1200`), a decimal with one or two places
/// (`200.5`, `200.50`), and a comma **only** as a well-formed thousands
/// separator — either Indian grouping (`1,00,000`) or international grouping
/// (`100,000`). A decimal comma (`80,50`), a stray comma (`1,5`) or a
/// mis-placed group (`1,00,00`) is refused with a message that quotes what was
/// typed, rather than being silently turned into a different number.
NumberParse parsePaise(String raw) =>
    parseGrouped(raw, Currency.minorUnitsPerMajor, 2, 'amount');

/// Shared integer parser for money (scale 100, 2 decimals) and for quantities
/// (scale 1000, 3 decimals). Returns the value in the smallest unit of [scale].
///
/// [scale] is the number of smallest units in one whole unit (100 for paise,
/// 1000 for milli-units); [maxDecimals] is how many decimal places are
/// allowed. The comma-grouping rule is identical for both so there is one
/// place that decides what a comma means.
NumberParse parseGrouped(
  String raw,
  int scale,
  int maxDecimals,
  String what,
) {
  final s = raw.trim();
  if (s.isEmpty) return NumberParse.fail('Enter a $what.');

  final dot = s.indexOf('.');
  if (s.indexOf('.', dot + 1) != -1) {
    return NumberParse.fail('"$s" has more than one decimal point.');
  }
  final intPart = dot == -1 ? s : s.substring(0, dot);
  final fracPart = dot == -1 ? '' : s.substring(dot + 1);

  if (intPart.isEmpty) {
    return NumberParse.fail('Write it like 1200 or 1,200 — "$s" has no whole part.');
  }
  if (!_validGrouping(intPart)) {
    return NumberParse.fail(
      'Could not read "$s". Use 1200, or group with commas as 1,00,000 or 100,000.',
    );
  }
  if (fracPart.isNotEmpty && !RegExp(r'^\d+$').hasMatch(fracPart)) {
    return NumberParse.fail('"$s" has something other than digits after the point.');
  }
  if (fracPart.length > maxDecimals) {
    return NumberParse.fail('Keep at most $maxDecimals decimal places — "$s" has more.');
  }

  final digits = intPart.replaceAll(',', '');
  final major = int.tryParse(digits);
  if (major == null) return NumberParse.fail('"$s" is not a number.');
  if (major > maxAmountMinor ~/ scale) {
    return NumberParse.fail('"$s" is larger than this tool handles.');
  }
  final frac = fracPart.isEmpty
      ? 0
      : int.parse(fracPart.padRight(maxDecimals, '0'));
  return NumberParse.ok(major * scale + frac);
}

/// Whether [intPart] is either plain digits or a correctly grouped number.
///
/// Plain: `1200`. Indian: a 1-2 digit lead, then any number of 2-digit groups,
/// then one 3-digit group — `1,00,000`, `12,34,567`. International: a 1-3 digit
/// lead, then one or more 3-digit groups — `100,000`, `1,234,567`.
bool _validGrouping(String intPart) {
  if (RegExp(r'^\d+$').hasMatch(intPart)) return true;
  final indian = RegExp(r'^\d{1,2}(,\d{2})*,\d{3}$');
  final western = RegExp(r'^\d{1,3}(,\d{3})+$');
  return indian.hasMatch(intPart) || western.hasMatch(intPart);
}
