/// Plain-text and CSV export of the register and of one bill.
///
/// There is no cloud backup, so this is the backup, and the receipt a customer
/// can be handed. The bill layout here is **this tool's own plain working
/// layout** — it is not a prescribed statutory invoice and carries no GST or
/// tax fields; check it against whatever your trade requires before you rely
/// on it as an invoice. Producing the text is pure; sharing it is the UI's job.
///
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

import 'bill.dart';
import 'dates.dart';
import 'money.dart';
import 'register.dart';
import 'units.dart';

/// Quotes a CSV field per RFC 4180 when it holds a comma, quote or line break.
String csvEscape(String field) {
  final needsQuotes = field.contains(',') ||
      field.contains('"') ||
      field.contains('\n') ||
      field.contains('\r');
  if (!needsQuotes) return field;
  return '"${field.replaceAll('"', '""')}"';
}

/// The whole register as CSV, one row per bill line, oldest bill first.
///
/// Amounts are plain decimals with no symbol so a spreadsheet reads them as
/// numbers; the currency is named in the header. `active` is `no` for a bill
/// a later correction replaced, so a reader can reconcile to the same total
/// the app shows.
String exportRegisterCsv(Register register, Currency currency) {
  final cur = currency.code.toLowerCase();
  final rows = <String>[
    'bill_no,date,time,active,supersedes_bill_no,line,item,unit,quantity,'
        'rate_$cur,kind,cut_charge_$cur,line_total_$cur,note',
  ];
  final bills = [...register.bills]..sort((a, b) => a.at.compareTo(b.at));
  for (final b in bills) {
    final active = register.isSuperseded(b.id) ? 'no' : 'yes';
    final supersedesNo = b.supersedesId == null
        ? ''
        : (register.byId(b.supersedesId!)?.billNo.toString() ?? '');
    var lineNo = 0;
    for (final l in b.lines) {
      lineNo++;
      rows.add(<String>[
        b.billNo.toString(),
        formatDate(b.at),
        formatTime(b.at),
        active,
        supersedesNo,
        lineNo.toString(),
        csvEscape(l.name),
        l.unit.code,
        milliToInputString(l.qtyMilli),
        minorToDecimalString(l.ratePaise),
        l.kind.code,
        minorToDecimalString(l.cutChargePaise),
        minorToDecimalString(l.lineTotal),
        csvEscape(l.note),
      ].join(','));
    }
  }
  return '${rows.join('\n')}\n';
}

/// A plain-text receipt for one bill, for handing to a customer or keeping.
String billReceiptText(
  FinalisedBill bill,
  Currency currency, {
  String shopName = '',
}) {
  final c = currency;
  final lines = <String>[
    if (shopName.trim().isNotEmpty) shopName.trim(),
    'Bill no. ${bill.billNo}',
    '${formatDayMonthYear(bill.at)}  ${formatTime(bill.at)}',
    if (bill.isCorrection) '(correction of an earlier bill)',
    '',
  ];
  for (final l in bill.lines) {
    final qty = formatQuantity(l.qtyMilli, l.unit);
    final rate = '${formatMoney(l.ratePaise, c)} ${l.unit.rateLabel}';
    final mark = l.kind == LineKind.salesReturn ? 'RETURN  ' : '';
    lines.add('$mark${l.name}');
    final slab = l.slabApplied
        ? ' (slab from ${formatQuantity(l.appliedSlabMinMilli, l.unit)})'
        : '';
    // Show the goods value on the quantity line (negative for a return); any
    // cutting charge is a separate line so "qty x rate = goods" always reads
    // true.
    final goods = l.kind == LineKind.salesReturn ? -l.goodsMinor : l.goodsMinor;
    lines.add('  $qty x $rate$slab = ${formatMoney(goods, c)}');
    if (l.cutChargePaise > 0) {
      lines.add('  + cutting ${formatMoney(l.cutChargePaise, c)}'
          ' = ${formatMoney(l.lineTotal, c)}');
    }
    if (l.note.isNotEmpty) lines.add('  ${l.note}');
  }
  lines
    ..add('')
    ..add('Total: ${formatMoney(bill.total, c)}');
  if (bill.note.isNotEmpty) lines.add(bill.note);
  lines.add('');
  lines.add('Plain working layout, not a statutory tax invoice.');
  return '${lines.join('\n')}\n';
}
