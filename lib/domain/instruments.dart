/// Reverification tracking for the shop's weights and measures.
///
/// A hardware shop that sells by weight and length must weigh and measure on
/// instruments that are verified under the Legal Metrology (General) Rules
/// 2011, and reverified before they fall due. This file holds the one place
/// the reverification intervals live, each annotated with its source, and
/// computes the next-due date and a status from them. It never calls an
/// instrument "compliant" or "legal": it shows the rule and the date, and the
/// shopkeeper reads the verdict.
///
/// The intervals are a user-overridable default. Rule 27(2), as amended by
/// G.S.R. 905(E) of 18 December 2025 (Seventh Amendment), sets 24 months for
/// weights, capacity and length measures, tapes, beam scales, counter machines
/// and fuel dispensers; 60 months for storage tanks; and 12 months for every
/// other weight or measure. Electronic scales and weighbridges are not named
/// in the 24-month list, so this tool reads them as 12 months and marks that
/// reading UNVERIFIED — confirm it against the current rule and your
/// instrument's own certificate.
///
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

import 'dates.dart';

/// The citation shown beside every default interval in the UI.
const String reverificationRule =
    'Legal Metrology (General) Rules 2011, rule 27(2), as amended by '
    'G.S.R. 905(E), 18 Dec 2025 (Seventh Amendment)';

/// A kind of weight or measure, with the default reverification interval this
/// tool seeds for it and where that interval comes from.
enum InstrumentKind {
  counterMachine('counter_machine', 'Counter machine / shop balance', 24, true),
  beamScale('beam_scale', 'Beam scale', 24, true),
  weights('weights', 'Standard weights', 24, true),
  lengthMeasure('length_measure', 'Length measure / metre rod', 24, true),
  tape('tape', 'Measuring tape', 24, true),
  capacityMeasure('capacity_measure', 'Capacity measure', 24, true),
  electronicScale('electronic_scale', 'Electronic / digital scale', 12, false),
  weighbridge('weighbridge', 'Weighbridge', 12, false),
  storageTank('storage_tank', 'Storage tank', 60, true),
  other('other', 'Other weight or measure', 12, true);

  const InstrumentKind(
      this.code, this.label, this.defaultIntervalMonths, this.intervalVerified);

  final String code;
  final String label;

  /// The default reverification interval, in months, before any override.
  final int defaultIntervalMonths;

  /// Whether that default is stated in the rule for this kind (true), or is
  /// this tool's reading of "every other weight or measure" (false — show it
  /// as "check current rules").
  final bool intervalVerified;

  static InstrumentKind fromCode(String? code) {
    for (final k in InstrumentKind.values) {
      if (k.code == code) return k;
    }
    return InstrumentKind.other;
  }
}

/// Where an instrument stands against its next reverification.
enum ReverificationStatus { ok, dueSoon, overdue }

/// One of the shop's weights or measures.
class Instrument {
  Instrument({
    required this.id,
    required this.name,
    required this.kind,
    required this.lastVerified,
    this.intervalMonthsOverride,
    this.nextDueOverride,
    this.certificateNo = '',
  }) {
    if (name.trim().isEmpty) {
      throw ArgumentError.value(name, 'name', 'must not be empty');
    }
    if (intervalMonthsOverride != null && intervalMonthsOverride! <= 0) {
      throw ArgumentError.value(
          intervalMonthsOverride, 'intervalMonthsOverride', 'must be positive');
    }
  }

  final String id;
  final String name;
  final InstrumentKind kind;

  /// The date of the last verification stamp, or of a reverification after a
  /// repair or reinstallation (the rule requires reverification then too).
  final DateTime lastVerified;

  /// An interval the owner set in place of the default for this kind.
  final int? intervalMonthsOverride;

  /// A next-due date the owner copied straight off the certificate, used in
  /// place of the computed one.
  final DateTime? nextDueOverride;

  final String certificateNo;

  /// The interval that applies, in months.
  int get intervalMonths => intervalMonthsOverride ?? kind.defaultIntervalMonths;

  /// Whether the interval in force is one the rule states for this kind, or an
  /// unverified reading / an owner override.
  bool get intervalVerified =>
      intervalMonthsOverride == null && kind.intervalVerified;

  /// When reverification is next due: the date off the certificate if the
  /// owner entered one, otherwise the last verification plus the interval.
  DateTime get nextDue =>
      nextDueOverride ?? addMonths(lastVerified, intervalMonths);

  /// Whole calendar days from [now] until due; negative when overdue.
  int daysUntilDue(DateTime now) => daysBetween(now, nextDue);

  /// The status as of [now]. "Due soon" is the 30 days before the date.
  ReverificationStatus statusAt(DateTime now, {int soonDays = 30}) {
    final days = daysUntilDue(now);
    if (days < 0) return ReverificationStatus.overdue;
    if (days <= soonDays) return ReverificationStatus.dueSoon;
    return ReverificationStatus.ok;
  }

  Instrument copyWith({
    String? name,
    InstrumentKind? kind,
    DateTime? lastVerified,
    int? intervalMonthsOverride,
    bool clearIntervalOverride = false,
    DateTime? nextDueOverride,
    bool clearNextDueOverride = false,
    String? certificateNo,
  }) =>
      Instrument(
        id: id,
        name: name ?? this.name,
        kind: kind ?? this.kind,
        lastVerified: lastVerified ?? this.lastVerified,
        intervalMonthsOverride: clearIntervalOverride
            ? null
            : (intervalMonthsOverride ?? this.intervalMonthsOverride),
        nextDueOverride: clearNextDueOverride
            ? null
            : (nextDueOverride ?? this.nextDueOverride),
        certificateNo: certificateNo ?? this.certificateNo,
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'name': name,
        'kind': kind.code,
        'lastVerified': lastVerified.toIso8601String(),
        if (intervalMonthsOverride != null)
          'intervalMonthsOverride': intervalMonthsOverride,
        if (nextDueOverride != null)
          'nextDueOverride': nextDueOverride!.toIso8601String(),
        if (certificateNo.isNotEmpty) 'certificateNo': certificateNo,
      };

  static Instrument? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'];
    final name = raw['name'];
    final last = DateTime.tryParse(
        raw['lastVerified'] is String ? raw['lastVerified'] as String : '');
    if (id is! String || id.isEmpty) return null;
    if (name is! String || name.trim().isEmpty) return null;
    if (last == null) return null;
    final interval = raw['intervalMonthsOverride'];
    final nextDue = raw['nextDueOverride'];
    try {
      return Instrument(
        id: id,
        name: name,
        kind: InstrumentKind.fromCode(raw['kind'] as String?),
        lastVerified: last,
        intervalMonthsOverride:
            interval is int && interval > 0 ? interval : null,
        nextDueOverride:
            nextDue is String ? DateTime.tryParse(nextDue) : null,
        certificateNo:
            raw['certificateNo'] is String ? raw['certificateNo'] as String : '',
      );
    } on ArgumentError {
      return null;
    }
  }
}

/// The shop's list of weights and measures. Immutable.
class InstrumentRegister {
  const InstrumentRegister({this.instruments = const <Instrument>[]});

  static const InstrumentRegister empty = InstrumentRegister();

  final List<Instrument> instruments;

  Instrument? byId(String id) {
    for (final i in instruments) {
      if (i.id == id) return i;
    }
    return null;
  }

  /// Instruments ordered most urgent first (overdue, then soonest due), so the
  /// one that needs attention is at the top.
  List<Instrument> byUrgency(DateTime now) {
    final out = [...instruments]
      ..sort((a, b) => a.daysUntilDue(now).compareTo(b.daysUntilDue(now)));
    return out;
  }

  /// How many are overdue or due soon as of [now] — the badge on the tab.
  int dueCount(DateTime now) => instruments
      .where((i) => i.statusAt(now) != ReverificationStatus.ok)
      .length;

  InstrumentRegister withInstrument(Instrument instrument) {
    final next = instruments.where((i) => i.id != instrument.id).toList()
      ..add(instrument);
    return InstrumentRegister(instruments: next);
  }

  InstrumentRegister withoutInstrument(String id) => InstrumentRegister(
      instruments: instruments.where((i) => i.id != id).toList());

  Map<String, dynamic> toJson() => <String, dynamic>{
        'instruments': instruments.map((i) => i.toJson()).toList(),
      };

  static InstrumentRegister fromJson(Object? raw) {
    if (raw is! Map) return InstrumentRegister.empty;
    final list = <Instrument>[];
    final rawList = raw['instruments'];
    if (rawList is List) {
      for (final item in rawList) {
        final i = Instrument.fromJson(item);
        if (i != null && list.every((x) => x.id != i.id)) list.add(i);
      }
    }
    return InstrumentRegister(instruments: list);
  }
}
