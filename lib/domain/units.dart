/// The selling units a hardware counter uses, and quantities measured in them.
///
/// A hardware shop sells the same trip to the till in four different units:
/// pieces of this, metres of that, kilos of nails, bundles of wire. Each SKU
/// carries its own unit, and a bill line is a quantity in that unit. This file
/// is the one place that knows which units can be a fraction and how a
/// quantity is stored, parsed and shown.
///
/// A quantity is held as an integer number of **milli-units** (thousandths of
/// the selling unit): 7 pieces is `7000`, 2.25 kg is `2250`, 3.5 m is `3500`.
/// Thousandths cover a gram and a millimetre, finer than any counter weighs or
/// measures, and keep the line arithmetic in integers.
///
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

import 'money.dart';

/// One milli-unit = one thousandth of a selling unit.
const int milliPerUnit = 1000;

/// A selling unit. [fractional] units (metre, kg) may be a decimal quantity;
/// the others (piece, bundle) are whole counts only.
enum Unit {
  piece('piece', 'pc', 'pcs', 'per piece', false),
  metre('metre', 'm', 'm', 'per metre', true),
  kg('kilogram', 'kg', 'kg', 'per kg', true),
  bundle('bundle', 'bundle', 'bundles', 'per bundle', false);

  const Unit(this.code, this.abbrevOne, this.abbrevMany, this.rateLabel,
      this.fractional);

  /// Stable string stored in the data file and export.
  final String code;

  /// Short label for a quantity of one (`1 pc`, `1 m`).
  final String abbrevOne;

  /// Short label for a plural quantity (`7 pcs`, `4 bundles`).
  final String abbrevMany;

  /// How the rate reads, e.g. `per kg`.
  final String rateLabel;

  /// Whether a quantity in this unit may have a fractional part.
  final bool fractional;

  static Unit fromCode(String? code) {
    for (final u in Unit.values) {
      if (u.code == code) return u;
    }
    return Unit.piece;
  }
}

/// Reads a quantity a person typed, in the SKU's own [unit].
///
/// Shares the grouping and decimal rules with money ([parsePaise]) so a comma
/// means the same thing everywhere. A fractional unit (metre, kg) allows up to
/// three decimal places; a whole unit (piece, bundle) refuses any decimal with
/// a message rather than rounding it away. Zero and negative are refused — a
/// line with no quantity is a mistake, and the sale/return direction is held
/// separately, never in the quantity's sign.
NumberParse parseQuantity(String raw, Unit unit) {
  final parsed = parseGrouped(raw, milliPerUnit, 3, 'quantity');
  if (!parsed.ok) return parsed;
  final milli = parsed.value!;
  if (milli <= 0) {
    return const NumberParse.fail('The quantity must be more than zero.');
  }
  if (!unit.fractional && milli % milliPerUnit != 0) {
    return NumberParse.fail(
      '${_titleCase(unit.code)} is sold whole — type a round number like 1 or 7.',
    );
  }
  return parsed;
}

/// Formats [milli] milli-units in [unit] for display: `7 pcs`, `2.25 kg`,
/// `3.5 m`, `1 bundle`. Trailing zeros in the fraction are dropped.
String formatQuantity(int milli, Unit unit) {
  final negative = milli < 0;
  final abs = negative ? -milli : milli;
  final whole = abs ~/ milliPerUnit;
  final frac = abs % milliPerUnit;
  final sign = negative ? '-' : '';
  final abbrev = (abs == milliPerUnit) ? unit.abbrevOne : unit.abbrevMany;
  if (frac == 0) return '$sign$whole $abbrev';
  var f = frac.toString().padLeft(3, '0');
  f = f.replaceAll(RegExp(r'0+$'), '');
  return '$sign$whole.$f $abbrev';
}

/// Renders [milli] for a text field the shopkeeper edits: `7`, `2.25`, `3.5`.
/// No unit and no grouping, so it reads straight back through [parseQuantity].
String milliToInputString(int milli) {
  final negative = milli < 0;
  final abs = negative ? -milli : milli;
  final whole = abs ~/ milliPerUnit;
  final frac = abs % milliPerUnit;
  final sign = negative ? '-' : '';
  if (frac == 0) return '$sign$whole';
  var f = frac.toString().padLeft(3, '0').replaceAll(RegExp(r'0+$'), '');
  return '$sign$whole.$f';
}

String _titleCase(String s) =>
    s.isEmpty ? s : '${s[0].toUpperCase()}${s.substring(1)}';
