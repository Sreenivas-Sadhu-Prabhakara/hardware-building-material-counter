import 'package:flutter_test/flutter_test.dart';
import 'package:hardware_counter/domain/bill.dart';
import 'package:hardware_counter/domain/export.dart';
import 'package:hardware_counter/domain/money.dart';
import 'package:hardware_counter/domain/register.dart';
import 'package:hardware_counter/domain/units.dart';

void main() {
  final bill = FinalisedBill(
    id: 'b',
    billNo: 7,
    at: DateTime(2026, 12, 29, 14, 30),
    lines: [
      BillLine(
        id: 'l1',
        skuId: 's',
        name: 'PVC pipe, 1/2"',
        unit: Unit.metre,
        qtyMilli: 6000,
        ratePaise: 4500,
        appliedSlabMinMilli: 0,
        cutChargePaise: 2000,
        note: '2 cuts',
      ),
      BillLine(
        id: 'l2',
        skuId: 'n',
        name: 'nails',
        unit: Unit.kg,
        qtyMilli: 2500,
        ratePaise: 8000,
        appliedSlabMinMilli: 0,
        kind: LineKind.salesReturn,
      ),
    ],
  );

  test('CSV quotes a field with a comma and marks active bills', () {
    final reg = Register.empty.withBill(bill);
    final csv = exportRegisterCsv(reg, Currency.inr);
    expect(csv, contains('"PVC pipe, 1/2"""')); // comma + quote escaped
    expect(csv, contains(',yes,')); // active
    expect(csv, contains(',2.5,')); // kg quantity preserved
    expect(csv, contains('-200.00')); // return line total
  });

  test('a superseded bill is marked not active in the CSV', () {
    final correction = FinalisedBill(
      id: 'c',
      billNo: 8,
      at: DateTime(2026, 12, 29, 15),
      lines: [bill.lines.first],
      supersedesId: 'b',
    );
    final reg = Register.empty.withBill(bill).withBill(correction);
    final csv = exportRegisterCsv(reg, Currency.inr);
    final rows = csv.trim().split('\n');
    final billRows = rows.where((r) => r.startsWith('7,')).toList();
    expect(billRows, isNotEmpty);
    expect(billRows.every((r) => r.contains(',no,')), isTrue);
  });

  test('the receipt shows units, the cut charge and a non-statutory note', () {
    final text = billReceiptText(bill, Currency.inr, shopName: 'Shri Hardware');
    expect(text, contains('Shri Hardware'));
    expect(text, contains('Bill no. 7'));
    expect(text, contains('6 m x ₹45 per metre'));
    expect(text, contains('cutting ₹20'));
    expect(text, contains('RETURN'));
    expect(text, contains('2.5 kg'));
    expect(text, contains('not a statutory tax invoice'));
  });
}
