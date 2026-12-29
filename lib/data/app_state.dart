import 'package:flutter/foundation.dart';

import '../domain/bill.dart';
import '../domain/catalog.dart';
import '../domain/instruments.dart';
import '../domain/money.dart';
import '../domain/register.dart';
import '../domain/units.dart';
import 'shop_repository.dart';

/// Holds the one shop the app is showing, the bill being built at the counter,
/// and writes every committed change straight to the device.
///
/// All the arithmetic lives in the domain; this class decides only *when* to
/// save, where new ids come from, and — when the stored data could not be read
/// — refuses to write at all so a corrupt file is never overwritten.
class AppState extends ChangeNotifier {
  AppState(this._repository) {
    final result = _repository.load();
    _data = result.data;
    _damaged = result.damaged;
  }

  final ShopRepository _repository;

  late ShopData _data;
  ShopData get data => _data;

  /// True when the saved document could not be read. The app shows this and
  /// writes nothing until the owner discards the damaged data.
  bool _damaged = false;
  bool get isDamaged => _damaged;

  /// Set when the last write could not be stored, so the UI can say so rather
  /// than pretend the change is safe.
  String? _saveError;
  String? get saveError => _saveError;

  bool get isPersistent => _repository.isPersistent;

  // The bill being built. In memory only: a bill that was never finalised is
  // not a record, so it is not kept across a restart.
  Bill _draft = Bill.empty;
  Bill get draft => _draft;

  // When the current draft is being built as a correction of an earlier bill,
  // the id of that bill. The finalised correction names it; the earlier bill
  // is never touched.
  String? _correctingId;
  String? get correctingId => _correctingId;

  /// The bill number the draft is correcting, for the UI to show, or null.
  int? get correctingBillNo =>
      _correctingId == null ? null : _data.register.byId(_correctingId!)?.billNo;

  Catalog get catalog => _data.catalog;
  Register get register => _data.register;
  InstrumentRegister get instruments => _data.instruments;
  Currency get currency => _data.currency;
  String get shopName => _data.shopName;

  int _sequence = 0;
  String _newId(String prefix) {
    _sequence++;
    final stamp = DateTime.now().microsecondsSinceEpoch.toRadixString(36);
    return '$prefix-$stamp-$_sequence';
  }

  Future<void> _commit(ShopData next) async {
    if (_damaged) return; // never overwrite data we could not read
    _data = next;
    notifyListeners();
    final ok = await _repository.save(next);
    final error = ok ? null : 'This device would not store the last change.';
    if (error != _saveError) {
      _saveError = error;
      notifyListeners();
    }
  }

  // ----------------------------------------------------------- catalogue

  /// Creates a SKU, or returns an error when its name clashes with an existing
  /// one (matched with case, spaces and punctuation removed).
  String? addSku({
    required String name,
    required Unit unit,
    required List<Slab> slabs,
    String localName = '',
    int? piecesPerBundle,
  }) {
    if (_damaged) return _lockedMessage;
    if (name.trim().isEmpty) return 'Give the item a name.';
    final clash = _data.catalog.lookAlikes(name);
    if (clash.isNotEmpty) {
      return 'An item already reads the same: "${clash.first.name}". '
          'Edit that one instead of adding a second.';
    }
    final sku = Sku(
      id: _newId('s'),
      name: name.trim(),
      localName: localName.trim(),
      unit: unit,
      slabs: slabs,
      piecesPerBundle: piecesPerBundle,
    );
    _commit(_data.copyWith(catalog: _data.catalog.withSku(sku)));
    return null;
  }

  String? updateSku(
    String id, {
    required String name,
    required Unit unit,
    required List<Slab> slabs,
    String localName = '',
    int? piecesPerBundle,
  }) {
    if (_damaged) return _lockedMessage;
    final existing = _data.catalog.byId(id);
    if (existing == null) return 'That item is no longer in the list.';
    final clash = _data.catalog.lookAlikes(name, excludeId: id);
    if (clash.isNotEmpty) {
      return 'Another item reads the same: "${clash.first.name}".';
    }
    final sku = existing.copyWith(
      name: name.trim(),
      localName: localName.trim(),
      unit: unit,
      slabs: slabs,
      piecesPerBundle: piecesPerBundle,
      clearPiecesPerBundle: piecesPerBundle == null,
    );
    _commit(_data.copyWith(catalog: _data.catalog.withSku(sku)));
    return null;
  }

  void removeSku(String id) {
    if (_damaged) return;
    _commit(_data.copyWith(catalog: _data.catalog.withoutSku(id)));
  }

  // ------------------------------------------------------------- the bill

  /// Adds one line to the bill being built, priced from the SKU's own unit and
  /// slab. UI state only — nothing is recorded until the bill is finalised.
  void addLine({
    required Sku sku,
    required int qtyMilli,
    LineKind kind = LineKind.sale,
    int cutChargePaise = 0,
    String note = '',
  }) {
    _draft = _draft.withLine(BillLine.fromSku(
      id: _newId('l'),
      sku: sku,
      qtyMilli: qtyMilli,
      kind: kind,
      cutChargePaise: cutChargePaise,
      note: note,
    ));
    notifyListeners();
  }

  void removeLine(String lineId) {
    _draft = _draft.withoutLine(lineId);
    notifyListeners();
  }

  void clearDraft() {
    _draft = Bill.empty;
    _correctingId = null;
    notifyListeners();
  }

  /// Starts a new draft as the correction of [billId], seeding it with a copy
  /// of that bill's lines (new line ids) so the operator can adjust and
  /// re-finalise. The original stays untouched in the register. Refused when a
  /// draft is already being built, so one is never mistaken for the other.
  String? startCorrection(String billId) {
    if (_damaged) return _lockedMessage;
    if (!_draft.isEmpty) {
      return 'Finish or clear the bill on the counter first.';
    }
    final original = _data.register.byId(billId);
    if (original == null) return 'That bill is no longer in the register.';
    var draft = Bill.empty;
    for (final l in original.lines) {
      draft = draft.withLine(BillLine(
        id: _newId('l'),
        skuId: l.skuId,
        name: l.name,
        unit: l.unit,
        qtyMilli: l.qtyMilli,
        ratePaise: l.ratePaise,
        appliedSlabMinMilli: l.appliedSlabMinMilli,
        kind: l.kind,
        cutChargePaise: l.cutChargePaise,
        note: l.note,
      ));
    }
    _draft = draft;
    _correctingId = billId;
    notifyListeners();
    return null;
  }

  /// Finalises the bill being built into the register and clears the counter.
  /// Returns the finalised bill, or null if the draft is empty or writing is
  /// locked. A [supersedesId] marks this bill as the correction of an earlier
  /// one; the earlier one is never edited or removed.
  FinalisedBill? finaliseBill({String note = '', String? supersedesId}) {
    if (_damaged || _draft.isEmpty) return null;
    final bill = FinalisedBill(
      id: _newId('b'),
      billNo: _data.register.nextBillNo,
      at: DateTime.now(),
      lines: _draft.lines,
      note: note.trim(),
      supersedesId: supersedesId ?? _correctingId,
    );
    _commit(_data.copyWith(register: _data.register.withBill(bill)));
    _draft = Bill.empty;
    _correctingId = null;
    return bill;
  }

  // ----------------------------------------------------- instruments

  String? addInstrument({
    required String name,
    required InstrumentKind kind,
    required DateTime lastVerified,
    int? intervalMonthsOverride,
    DateTime? nextDueOverride,
    String certificateNo = '',
  }) {
    if (_damaged) return _lockedMessage;
    if (name.trim().isEmpty) return 'Name the instrument.';
    final instrument = Instrument(
      id: _newId('i'),
      name: name.trim(),
      kind: kind,
      lastVerified: lastVerified,
      intervalMonthsOverride: intervalMonthsOverride,
      nextDueOverride: nextDueOverride,
      certificateNo: certificateNo.trim(),
    );
    _commit(_data.copyWith(
        instruments: _data.instruments.withInstrument(instrument)));
    return null;
  }

  String? updateInstrument(
    String id, {
    required String name,
    required InstrumentKind kind,
    required DateTime lastVerified,
    int? intervalMonthsOverride,
    DateTime? nextDueOverride,
    String certificateNo = '',
  }) {
    if (_damaged) return _lockedMessage;
    final existing = _data.instruments.byId(id);
    if (existing == null) return 'That instrument is no longer listed.';
    final updated = existing.copyWith(
      name: name.trim(),
      kind: kind,
      lastVerified: lastVerified,
      intervalMonthsOverride: intervalMonthsOverride,
      clearIntervalOverride: intervalMonthsOverride == null,
      nextDueOverride: nextDueOverride,
      clearNextDueOverride: nextDueOverride == null,
      certificateNo: certificateNo.trim(),
    );
    _commit(_data.copyWith(
        instruments: _data.instruments.withInstrument(updated)));
    return null;
  }

  void removeInstrument(String id) {
    if (_damaged) return;
    _commit(_data.copyWith(
        instruments: _data.instruments.withoutInstrument(id)));
  }

  // -------------------------------------------------------------- settings

  void setCurrency(Currency currency) {
    if (_damaged) return;
    _commit(_data.copyWith(currency: currency));
  }

  void setShopName(String name) {
    if (_damaged) return;
    _commit(_data.copyWith(shopName: name.trim()));
  }

  /// Empties everything on this device and unlocks writing. Used both by
  /// "delete all" and by "discard damaged data". There is no copy elsewhere,
  /// so the caller confirms first.
  Future<void> deleteEverything() async {
    await _repository.clear();
    _data = ShopData.empty;
    _draft = Bill.empty;
    _damaged = false;
    _saveError = null;
    notifyListeners();
  }

  static const String _lockedMessage =
      'The saved data could not be read, so the app will not change it. '
      'Discard the damaged data first.';
}
