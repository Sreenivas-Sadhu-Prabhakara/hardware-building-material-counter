/// A counter bill and the arithmetic of one line.
///
/// A line is a snapshot: it keeps the name, unit, the rate that was actually
/// applied and the quantity, so that editing or deleting the SKU afterwards
/// never rewrites a bill that was already made. The line total is computed in
/// integers — the rate (minor units per unit) times the quantity (milli-units)
/// divided by 1000 — and rounded half up to the nearest minor unit.
///
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

import 'catalog.dart';
import 'units.dart';

/// Whether a line sells goods or takes them back.
enum LineKind {
  sale,
  salesReturn;

  String get code => this == LineKind.sale ? 'sale' : 'return';

  static LineKind fromCode(String? code) =>
      code == 'return' ? LineKind.salesReturn : LineKind.sale;
}

/// The goods value of a line, in minor units: rate (minor units per whole
/// unit) times quantity (milli-units) divided by 1000, rounded **half up** to
/// the nearest minor unit. Always non-negative; the sale/return direction is
/// applied by [BillLine.lineTotal], never folded into this number.
int lineGoodsMinor(int ratePaise, int qtyMilli) {
  final scaled = ratePaise * qtyMilli; // minor units * 1000
  return (scaled + milliPerUnit ~/ 2) ~/ milliPerUnit;
}

/// One line of a bill.
class BillLine {
  BillLine({
    required this.id,
    required this.skuId,
    required this.name,
    required this.unit,
    required this.qtyMilli,
    required this.ratePaise,
    required this.appliedSlabMinMilli,
    this.kind = LineKind.sale,
    this.cutChargePaise = 0,
    this.note = '',
  }) {
    if (qtyMilli <= 0) {
      throw ArgumentError.value(qtyMilli, 'qtyMilli', 'must be greater than zero');
    }
    if (ratePaise <= 0) {
      throw ArgumentError.value(ratePaise, 'ratePaise', 'must be greater than zero');
    }
    if (cutChargePaise < 0) {
      throw ArgumentError.value(cutChargePaise, 'cutChargePaise', 'cannot be negative');
    }
    if (kind == LineKind.salesReturn && cutChargePaise != 0) {
      throw ArgumentError('a return line carries no cut charge');
    }
  }

  /// Builds a line from a catalogue SKU, picking the slab that applies to the
  /// quantity and snapshotting its rate. A cut charge is kept only for a sale.
  factory BillLine.fromSku({
    required String id,
    required Sku sku,
    required int qtyMilli,
    LineKind kind = LineKind.sale,
    int cutChargePaise = 0,
    String note = '',
  }) {
    final slab = sku.slabFor(qtyMilli);
    return BillLine(
      id: id,
      skuId: sku.id,
      name: sku.name,
      unit: sku.unit,
      qtyMilli: qtyMilli,
      ratePaise: slab.ratePaise,
      appliedSlabMinMilli: slab.minQtyMilli,
      kind: kind,
      cutChargePaise: kind == LineKind.salesReturn ? 0 : cutChargePaise,
      note: note,
    );
  }

  final String id;

  /// The SKU this came from. May no longer exist in the catalogue; the line
  /// still prices itself from its own snapshot.
  final String skuId;
  final String name;
  final Unit unit;
  final int qtyMilli;

  /// The rate that was applied, snapshotted in minor units per unit.
  final int ratePaise;

  /// The minimum quantity of the slab that was applied, so the bill can show
  /// which slab the rate came from.
  final int appliedSlabMinMilli;

  final LineKind kind;
  final int cutChargePaise;
  final String note;

  /// Goods value before direction, in minor units.
  int get goodsMinor => lineGoodsMinor(ratePaise, qtyMilli);

  /// The line's contribution to the bill, in minor units. A sale adds goods
  /// plus any cut charge; a return subtracts the goods value.
  int get lineTotal => kind == LineKind.salesReturn
      ? -goodsMinor
      : goodsMinor + cutChargePaise;

  /// Whether a positive quantity at a positive rate still rounded to a zero
  /// goods value — so the UI can say so instead of showing a free line.
  bool get roundsToZero => goodsMinor == 0;

  /// Whether a slab other than the base rate applied.
  bool get slabApplied => appliedSlabMinMilli > 0;

  BillLine copyWith({LineKind? kind}) => BillLine(
        id: id,
        skuId: skuId,
        name: name,
        unit: unit,
        qtyMilli: qtyMilli,
        ratePaise: ratePaise,
        appliedSlabMinMilli: appliedSlabMinMilli,
        kind: kind ?? this.kind,
        cutChargePaise: (kind ?? this.kind) == LineKind.salesReturn
            ? 0
            : cutChargePaise,
        note: note,
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'skuId': skuId,
        'name': name,
        'unit': unit.code,
        'qtyMilli': qtyMilli,
        'ratePaise': ratePaise,
        'appliedSlabMinMilli': appliedSlabMinMilli,
        'kind': kind.code,
        if (cutChargePaise != 0) 'cutChargePaise': cutChargePaise,
        if (note.isNotEmpty) 'note': note,
      };

  static BillLine? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'];
    final skuId = raw['skuId'];
    final name = raw['name'];
    final qty = raw['qtyMilli'];
    final rate = raw['ratePaise'];
    final slabMin = raw['appliedSlabMinMilli'];
    if (id is! String || id.isEmpty) return null;
    if (skuId is! String) return null;
    if (name is! String || name.trim().isEmpty) return null;
    if (qty is! int || qty <= 0) return null;
    if (rate is! int || rate <= 0) return null;
    if (slabMin is! int || slabMin < 0) return null;
    final cut = raw['cutChargePaise'];
    final kind = LineKind.fromCode(raw['kind'] as String?);
    try {
      return BillLine(
        id: id,
        skuId: skuId,
        name: name,
        unit: Unit.fromCode(raw['unit'] as String?),
        qtyMilli: qty,
        ratePaise: rate,
        appliedSlabMinMilli: slabMin,
        kind: kind,
        cutChargePaise: kind == LineKind.salesReturn || cut is! int || cut < 0
            ? 0
            : cut,
        note: raw['note'] is String ? raw['note'] as String : '',
      );
    } on ArgumentError {
      return null;
    }
  }
}

/// A bill being built at the counter — not yet a record. Lines can be added
/// and removed freely until it is finalised into the register.
class Bill {
  const Bill({this.lines = const <BillLine>[]});

  static const Bill empty = Bill();

  final List<BillLine> lines;

  bool get isEmpty => lines.isEmpty;

  /// Sum of the goods value of sale lines (before cut charges).
  int get saleGoods =>
      lines.where((l) => l.kind == LineKind.sale).fold(0, (s, l) => s + l.goodsMinor);

  /// Sum of the goods value of return lines, as a positive number.
  int get returnGoods => lines
      .where((l) => l.kind == LineKind.salesReturn)
      .fold(0, (s, l) => s + l.goodsMinor);

  /// Sum of all cut charges.
  int get cutCharges => lines.fold(0, (s, l) => s + l.cutChargePaise);

  /// What the bill comes to, in minor units. Returns subtract; a bill that is
  /// all returns is negative (a refund).
  int get total => lines.fold(0, (s, l) => s + l.lineTotal);

  bool get hasReturns => lines.any((l) => l.kind == LineKind.salesReturn);

  Bill withLine(BillLine line) => Bill(lines: <BillLine>[...lines, line]);

  Bill withoutLine(String lineId) =>
      Bill(lines: lines.where((l) => l.id != lineId).toList());
}
