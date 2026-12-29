/// The sales register: every bill the shop has finalised.
///
/// A finalised bill is a receipt, so the register is **append-only**. There is
/// no edit and no delete. To correct a bill you finalise a new one that names
/// the bill it replaces ([FinalisedBill.supersedesId]); both stay in the
/// register, the original visibly struck through, and the day's total is
/// always **derived by replaying** the register — a superseded bill drops out,
/// its replacement counts — never a stored running total that a late
/// correction could leave stale.
///
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

import 'bill.dart';
import 'dates.dart';

/// One finalised bill. Its lines are the snapshot taken when it was made.
class FinalisedBill {
  FinalisedBill({
    required this.id,
    required this.billNo,
    required this.at,
    required this.lines,
    this.note = '',
    this.supersedesId,
  }) {
    if (lines.isEmpty) {
      throw ArgumentError('a finalised bill must have at least one line');
    }
  }

  final String id;

  /// A number shown to the customer, unique and increasing within this device.
  final int billNo;

  /// When it was finalised.
  final DateTime at;

  final List<BillLine> lines;
  final String note;

  /// The id of the bill this one corrects, or `null` for an ordinary bill.
  final String? supersedesId;

  /// The bill's total, in minor units, replayed from its own lines.
  int get total => lines.fold(0, (s, l) => s + l.lineTotal);

  bool get isCorrection => supersedesId != null;

  bool get hasReturns => lines.any((l) => l.kind == LineKind.salesReturn);

  String dayKey() => formatDate(at);

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'billNo': billNo,
        'at': at.toIso8601String(),
        'lines': lines.map((l) => l.toJson()).toList(),
        if (note.isNotEmpty) 'note': note,
        if (supersedesId != null) 'supersedesId': supersedesId,
      };

  static FinalisedBill? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'];
    final billNo = raw['billNo'];
    final at = DateTime.tryParse(raw['at'] is String ? raw['at'] as String : '');
    if (id is! String || id.isEmpty) return null;
    if (billNo is! int || billNo <= 0) return null;
    if (at == null) return null;
    final rawLines = raw['lines'];
    if (rawLines is! List || rawLines.isEmpty) return null;
    final lines = <BillLine>[];
    for (final l in rawLines) {
      final line = BillLine.fromJson(l);
      if (line != null) lines.add(line);
    }
    if (lines.isEmpty) return null;
    final sup = raw['supersedesId'];
    try {
      return FinalisedBill(
        id: id,
        billNo: billNo,
        at: at,
        lines: lines,
        note: raw['note'] is String ? raw['note'] as String : '',
        supersedesId: sup is String && sup.isNotEmpty ? sup : null,
      );
    } on ArgumentError {
      return null;
    }
  }
}

/// A day's finalised takings, derived.
class DayTally {
  const DayTally({
    required this.dayKey,
    required this.total,
    required this.billCount,
  });

  final String dayKey;
  final int total;
  final int billCount;
}

/// The append-only register.
class Register {
  const Register({this.bills = const <FinalisedBill>[]});

  static const Register empty = Register();

  final List<FinalisedBill> bills;

  /// The ids of bills that some other bill supersedes — replaced, so they drop
  /// out of every total. Computed over the whole register, so the answer does
  /// not depend on the order corrections were recorded in.
  Set<String> get supersededIds {
    final out = <String>{};
    for (final b in bills) {
      final s = b.supersedesId;
      if (s != null) out.add(s);
    }
    return out;
  }

  /// Bills that still count: not replaced by a later correction. Newest first.
  List<FinalisedBill> get activeBills {
    final dead = supersededIds;
    final out = bills.where((b) => !dead.contains(b.id)).toList()
      ..sort((a, b) => b.at.compareTo(a.at));
    return out;
  }

  /// The whole register, newest first, including superseded bills (shown
  /// struck through by the UI).
  List<FinalisedBill> get allNewestFirst {
    final out = [...bills]..sort((a, b) => b.at.compareTo(a.at));
    return out;
  }

  FinalisedBill? byId(String id) {
    for (final b in bills) {
      if (b.id == id) return b;
    }
    return null;
  }

  bool isSuperseded(String id) => supersededIds.contains(id);

  /// The grand total of all active bills, in minor units.
  int get grandTotal =>
      activeBills.fold(0, (s, b) => s + b.total);

  int get nextBillNo {
    var max = 0;
    for (final b in bills) {
      if (b.billNo > max) max = b.billNo;
    }
    return max + 1;
  }

  /// Takings per calendar day over the active bills, most recent day first.
  List<DayTally> dayTallies() {
    final totals = <String, int>{};
    final counts = <String, int>{};
    for (final b in activeBills) {
      final k = b.dayKey();
      totals[k] = (totals[k] ?? 0) + b.total;
      counts[k] = (counts[k] ?? 0) + 1;
    }
    final keys = totals.keys.toList()..sort((a, b) => b.compareTo(a));
    return [
      for (final k in keys)
        DayTally(dayKey: k, total: totals[k]!, billCount: counts[k]!),
    ];
  }

  /// The total of active bills finalised on [dayKey].
  int totalForDay(String dayKey) => activeBills
      .where((b) => b.dayKey() == dayKey)
      .fold(0, (s, b) => s + b.total);

  Register withBill(FinalisedBill bill) =>
      Register(bills: <FinalisedBill>[...bills, bill]);

  Map<String, dynamic> toJson() =>
      <String, dynamic>{'bills': bills.map((b) => b.toJson()).toList()};

  static Register fromJson(Object? raw) {
    if (raw is! Map) return Register.empty;
    final bills = <FinalisedBill>[];
    final rawBills = raw['bills'];
    if (rawBills is List) {
      for (final item in rawBills) {
        final b = FinalisedBill.fromJson(item);
        if (b != null && bills.every((x) => x.id != b.id)) bills.add(b);
      }
    }
    return Register(bills: bills);
  }
}
