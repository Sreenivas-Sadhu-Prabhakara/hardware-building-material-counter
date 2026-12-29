import 'package:flutter_test/flutter_test.dart';
import 'package:hardware_counter/domain/instruments.dart';

void main() {
  group('default intervals come from the rule, inferred ones are flagged', () {
    // Mislead-risk: showing an instrument as fine on a guessed interval. The
    // 24/60/12-month figures are from G.S.R. 905(E); the 12-month reading of
    // an electronic scale is this tool's inference and must not look certain.
    test('counter machine is 24 months, stated by the rule', () {
      const kind = InstrumentKind.counterMachine;
      expect(kind.defaultIntervalMonths, 24);
      expect(kind.intervalVerified, isTrue);
    });

    test('storage tank is 60 months', () {
      expect(InstrumentKind.storageTank.defaultIntervalMonths, 60);
    });

    test('electronic scale is read as 12 months but marked unverified', () {
      expect(InstrumentKind.electronicScale.defaultIntervalMonths, 12);
      expect(InstrumentKind.electronicScale.intervalVerified, isFalse);
      expect(InstrumentKind.weighbridge.intervalVerified, isFalse);
    });
  });

  group('next-due and status', () {
    final lastVerified = DateTime(2026, 1, 15);

    test('computed next-due is last verified plus the interval', () {
      final i = Instrument(
        id: 'a',
        name: 'Counter balance',
        kind: InstrumentKind.counterMachine,
        lastVerified: lastVerified,
      );
      expect(i.nextDue, DateTime(2028, 1, 15)); // +24 months
      expect(i.intervalVerified, isTrue);
    });

    test('status is overdue / due soon / ok against a given today', () {
      final i = Instrument(
        id: 'a',
        name: 'scale',
        kind: InstrumentKind.counterMachine,
        lastVerified: lastVerified,
      );
      expect(i.statusAt(DateTime(2028, 1, 16)),
          ReverificationStatus.overdue); // past due
      expect(i.statusAt(DateTime(2028, 1, 1)),
          ReverificationStatus.dueSoon); // within 30 days
      expect(
          i.statusAt(DateTime(2027, 6, 1)), ReverificationStatus.ok); // far off
    });

    test('a certificate date overrides the computed due date', () {
      final i = Instrument(
        id: 'a',
        name: 'scale',
        kind: InstrumentKind.counterMachine,
        lastVerified: lastVerified,
        nextDueOverride: DateTime(2027, 3, 1),
      );
      expect(i.nextDue, DateTime(2027, 3, 1));
    });

    test('an interval override marks the interval as not the rule default', () {
      final i = Instrument(
        id: 'a',
        name: 'scale',
        kind: InstrumentKind.counterMachine,
        lastVerified: lastVerified,
        intervalMonthsOverride: 12,
      );
      expect(i.intervalMonths, 12);
      expect(i.intervalVerified, isFalse);
    });
  });

  test('a reverification after repair resets the due date via lastVerified', () {
    // The rule requires reverification after repair or reinstallation.
    final before = Instrument(
      id: 'a',
      name: 'scale',
      kind: InstrumentKind.counterMachine,
      lastVerified: DateTime(2025, 1, 1),
    );
    final after = before.copyWith(lastVerified: DateTime(2026, 6, 1));
    expect(after.nextDue, DateTime(2028, 6, 1));
  });

  test('the register orders by urgency and counts what is due', () {
    final now = DateTime(2026, 12, 29);
    final reg = InstrumentRegister.empty
        .withInstrument(Instrument(
            id: 'ok',
            name: 'new scale',
            kind: InstrumentKind.counterMachine,
            lastVerified: DateTime(2026, 6, 1))) // due 2028, ok
        .withInstrument(Instrument(
            id: 'late',
            name: 'old tape',
            kind: InstrumentKind.tape,
            lastVerified: DateTime(2023, 1, 1))); // due 2025, overdue
    expect(reg.byUrgency(now).first.id, 'late');
    expect(reg.dueCount(now), 1);
  });

  test('json round-trips an instrument with overrides', () {
    final i = Instrument(
      id: 'a',
      name: 'scale',
      kind: InstrumentKind.electronicScale,
      lastVerified: DateTime(2026, 1, 1),
      nextDueOverride: DateTime(2027, 1, 1),
      certificateNo: 'LM/2026/42',
    );
    final back = Instrument.fromJson(i.toJson());
    expect(back, isNotNull);
    expect(back!.kind, InstrumentKind.electronicScale);
    expect(back.nextDue, DateTime(2027, 1, 1));
    expect(back.certificateNo, 'LM/2026/42');
  });
}
