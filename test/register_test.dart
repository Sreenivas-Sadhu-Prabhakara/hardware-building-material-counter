import 'package:flutter_test/flutter_test.dart';
import 'package:hardware_counter/domain/bill.dart';
import 'package:hardware_counter/domain/register.dart';
import 'package:hardware_counter/domain/units.dart';

BillLine _line(String id, int qtyMilli, int ratePaise) => BillLine(
      id: id,
      skuId: 's',
      name: 'item',
      unit: Unit.kg,
      qtyMilli: qtyMilli,
      ratePaise: ratePaise,
      appliedSlabMinMilli: 0,
    );

FinalisedBill _bill(
  String id,
  int no,
  DateTime at,
  int qtyMilli,
  int ratePaise, {
  String? supersedesId,
}) =>
    FinalisedBill(
      id: id,
      billNo: no,
      at: at,
      lines: [_line('$id-l', qtyMilli, ratePaise)],
      supersedesId: supersedesId,
    );

void main() {
  final d1 = DateTime(2026, 12, 20, 10);
  final d2 = DateTime(2026, 12, 21, 11);

  test('totals are derived by replaying the register', () {
    final r = Register.empty
        .withBill(_bill('a', 1, d1, 2000, 10000)) // ₹200
        .withBill(_bill('b', 2, d2, 1000, 5000)); // ₹50
    expect(r.grandTotal, 25000);
    expect(r.nextBillNo, 3);
  });

  group('a correction supersedes, and the total is the same recorded in any '
      'order', () {
    // Mislead-risk: a stored running total goes stale when a correction is
    // recorded late. Here the superseded bill drops out whatever the order.
    final original = _bill('a', 1, d1, 2000, 10000); // ₹200, wrong
    final correction =
        _bill('c', 2, d2, 1000, 10000, supersedesId: 'a'); // ₹100, right

    test('correction recorded after the original', () {
      final r = Register.empty.withBill(original).withBill(correction);
      expect(r.isSuperseded('a'), isTrue);
      expect(r.grandTotal, 10000); // only the correction counts
      expect(r.activeBills.map((b) => b.id), ['c']);
    });

    test('same total if the correction arrives before (replay order)', () {
      final r = Register.empty.withBill(correction).withBill(original);
      expect(r.grandTotal, 10000);
      expect(r.activeBills.map((b) => b.id).toSet(), {'c'});
    });

    test('the original is never removed; it stays in the full list', () {
      final r = Register.empty.withBill(original).withBill(correction);
      expect(r.bills.length, 2);
      expect(r.byId('a'), isNotNull);
      expect(r.allNewestFirst.length, 2);
    });
  });

  test('day tallies group active bills and exclude superseded ones', () {
    final r = Register.empty
        .withBill(_bill('a', 1, d1, 2000, 10000)) // 20/12 ₹200
        .withBill(_bill('b', 2, d1, 1000, 10000)) // 20/12 ₹100
        .withBill(_bill('c', 3, d2, 1000, 10000, supersedesId: 'a')); // 21/12 ₹100, drops 'a'
    final tallies = {for (final t in r.dayTallies()) t.dayKey: t};
    expect(tallies['2026-12-20']!.total, 10000); // only 'b' survives
    expect(tallies['2026-12-20']!.billCount, 1);
    expect(tallies['2026-12-21']!.total, 10000);
    expect(r.grandTotal, 20000);
  });

  test('a finalised bill must have at least one line', () {
    expect(
      () => FinalisedBill(id: 'x', billNo: 1, at: d1, lines: const []),
      throwsArgumentError,
    );
  });

  test('json round-trips the register', () {
    final r = Register.empty.withBill(_bill('a', 1, d1, 2500, 8000));
    final back = Register.fromJson(r.toJson());
    expect(back.bills.length, 1);
    expect(back.grandTotal, r.grandTotal);
  });
}
