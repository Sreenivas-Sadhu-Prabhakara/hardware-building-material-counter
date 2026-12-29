import 'package:flutter_test/flutter_test.dart';
import 'package:hardware_counter/domain/bill.dart';
import 'package:hardware_counter/domain/catalog.dart';
import 'package:hardware_counter/domain/units.dart';

void main() {
  group('line goods value is integer, rounded half up', () {
    // Mislead-risk: billing rate x fractional quantity with binary floats
    // drifts by a paise; a sub-paise line rounds to nothing and reads as free.
    test('exact products need no rounding', () {
      expect(lineGoodsMinor(4700, 2250), 10575); // ₹47/kg x 2.25kg = ₹105.75
      expect(lineGoodsMinor(1850, 3500), 6475); // ₹18.50/m x 3.5m = ₹64.75
      expect(lineGoodsMinor(1200, 7000), 8400); // ₹12 x 7pc = ₹84
    });

    test('half rounds up, below half rounds down', () {
      // rate 7 paise? use a case where rate*qty/1000 has a .5 remainder.
      expect(lineGoodsMinor(1000, 2345), 2345); // exact
      expect(lineGoodsMinor(333, 1500), 500); // 333*1.5=499.5 -> 500
      expect(lineGoodsMinor(333, 1499), 499); // 499.167 -> 499
    });

    test('a long sum does not drift (1000 lines of a third of a kg)', () {
      var total = 0;
      for (var i = 0; i < 1000; i++) {
        total += lineGoodsMinor(10000, 333); // ₹100/kg x 0.333kg
      }
      // Each line: 10000 paise x 0.333 = 3330 paise = ₹33.30; x1000 lines.
      expect(total, 3330 * 1000);
    });
  });

  test('a tiny quantity that rounds to zero is flagged, not hidden', () {
    // Mislead-risk: 0.004 kg at ₹10/kg = 0.04 paise -> 0; must not read free.
    final sku = Sku(
        id: 's',
        name: 'sand',
        unit: Unit.kg,
        slabs: const [Slab(minQtyMilli: 0, ratePaise: 1)]); // 1 paise/kg
    final line = BillLine.fromSku(id: 'l', sku: sku, qtyMilli: 400); // 0.4 kg
    expect(line.goodsMinor, 0);
    expect(line.roundsToZero, isTrue);
  });

  group('a bill mixes units and the total adds up', () {
    // Mislead-risk: a bundle rate applied to a piece quantity, or a rate from
    // one SKU used after switching SKU. Each line prices from its own SKU.
    final pipe = Sku(
        id: 'p',
        name: 'PVC pipe',
        unit: Unit.metre,
        slabs: const [Slab(minQtyMilli: 0, ratePaise: 4500)]); // ₹45/m
    final nails = Sku(
        id: 'n',
        name: 'nails',
        unit: Unit.kg,
        slabs: const [Slab(minQtyMilli: 0, ratePaise: 8000)]); // ₹80/kg
    final hinge = Sku(
        id: 'h',
        name: 'hinge',
        unit: Unit.piece,
        slabs: const [Slab(minQtyMilli: 0, ratePaise: 3500)]); // ₹35/pc
    final wire = Sku(
        id: 'w',
        name: 'wire bundle',
        unit: Unit.bundle,
        slabs: const [Slab(minQtyMilli: 0, ratePaise: 180000)], // ₹1800/bundle
        piecesPerBundle: 90);

    test('four units, one cut charge, one return', () {
      var bill = Bill.empty
          .withLine(BillLine.fromSku(
              id: '1', sku: pipe, qtyMilli: 6000, cutChargePaise: 2000)) // 6m + ₹20 cut
          .withLine(BillLine.fromSku(id: '2', sku: nails, qtyMilli: 2500)) // 2.5kg
          .withLine(BillLine.fromSku(id: '3', sku: hinge, qtyMilli: 4000)) // 4pc
          .withLine(BillLine.fromSku(id: '4', sku: wire, qtyMilli: 1000)) // 1 bundle
          .withLine(BillLine.fromSku(
              id: '5', sku: hinge, qtyMilli: 1000, kind: LineKind.salesReturn)); // return 1pc
      // 6*45=270 +20 cut ; 2.5*80=200 ; 4*35=140 ; 1*1800=1800 ; return 1*35=-35
      expect(bill.lines[0].lineTotal, 27000 + 2000);
      expect(bill.lines[1].lineTotal, 20000);
      expect(bill.lines[3].lineTotal, 180000);
      expect(bill.lines[4].lineTotal, -3500);
      expect(bill.total, 29000 + 20000 + 14000 + 180000 - 3500);
      expect(bill.hasReturns, isTrue);
      expect(bill.cutCharges, 2000);
    });

    test('a return never carries a cut charge', () {
      final line = BillLine.fromSku(
          id: 'r',
          sku: pipe,
          qtyMilli: 3000,
          kind: LineKind.salesReturn,
          cutChargePaise: 5000);
      expect(line.cutChargePaise, 0);
      expect(line.lineTotal, -13500); // -(3*45)
    });

    test('the line snapshots its SKU, so later edits do not rewrite it', () {
      final line = BillLine.fromSku(id: 'x', sku: nails, qtyMilli: 1000);
      expect(line.ratePaise, 8000);
      expect(line.name, 'nails');
      expect(line.unit, Unit.kg);
    });
  });

  test('a slab line records which slab it used', () {
    final nails = Sku(
        id: 'n',
        name: 'nails',
        unit: Unit.kg,
        slabs: const [
          Slab(minQtyMilli: 0, ratePaise: 12000),
          Slab(minQtyMilli: 50000, ratePaise: 10000),
        ]);
    final line = BillLine.fromSku(id: 'l', sku: nails, qtyMilli: 60000);
    expect(line.ratePaise, 10000);
    expect(line.slabApplied, isTrue);
    expect(line.appliedSlabMinMilli, 50000);
    expect(line.lineTotal, 60 * 10000); // 60kg x ₹100
  });
}
