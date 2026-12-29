/// The SKU catalog: the shop's price list.
///
/// A hardware shop keeps a long list — thousands of lines — and the counter
/// staff find a line by its local name, not a code. Each SKU carries its own
/// selling [unit] and its own price, which may be a single rate or a set of
/// quantity slabs. A bundle SKU may note how many pieces a bundle holds, for
/// the person at the counter to see; the tool never silently converts between
/// a bundle SKU and a piece SKU.
///
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

import 'money.dart';
import 'units.dart';

/// Strips a name down to letters and digits, lower-cased, so that
/// "G.I. pipe", "GI pipe" and "gi  pipe" are recognised as one name instead
/// of silently becoming three SKUs (and three different search results).
String normaliseName(String s) =>
    s.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');

/// One price step. From [minQtyMilli] (inclusive, in milli-units) upward, the
/// whole quantity on the line is charged at [ratePaise] per unit — an
/// "all units" slab, the way a hardware shop quotes ("fifty ke upar, das
/// rupaye"), not a tax-style marginal slab.
class Slab {
  const Slab({required this.minQtyMilli, required this.ratePaise});

  final int minQtyMilli;
  final int ratePaise;

  Map<String, dynamic> toJson() =>
      <String, dynamic>{'minQtyMilli': minQtyMilli, 'ratePaise': ratePaise};

  static Slab? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final min = raw['minQtyMilli'];
    final rate = raw['ratePaise'];
    if (min is! int || min < 0) return null;
    if (rate is! int || rate <= 0 || rate > maxAmountMinor) return null;
    return Slab(minQtyMilli: min, ratePaise: rate);
  }
}

/// A single stock line.
class Sku {
  /// Throws [ArgumentError] on a SKU that could never price a line: no slabs,
  /// or a lowest slab that does not start at zero (so some quantity would have
  /// no rate).
  Sku({
    required this.id,
    required this.name,
    required this.unit,
    required List<Slab> slabs,
    this.localName = '',
    this.piecesPerBundle,
  }) : slabs = _normalisedSlabs(slabs) {
    if (name.trim().isEmpty) {
      throw ArgumentError.value(name, 'name', 'must not be empty');
    }
  }

  final String id;
  final String name;

  /// The name staff say and search by — a Hindi, Tamil or Tagalog word, a
  /// local trade name. Optional; searched alongside [name].
  final String localName;

  final Unit unit;

  /// Price steps, sorted by [Slab.minQtyMilli] ascending, the first starting
  /// at zero. A flat-rate SKU has exactly one.
  final List<Slab> slabs;

  /// For a bundle SKU, how many pieces one bundle holds. Shown to the user as
  /// a note; never used to convert a bundle quantity into pieces automatically.
  final int? piecesPerBundle;

  static List<Slab> _normalisedSlabs(List<Slab> input) {
    if (input.isEmpty) {
      throw ArgumentError.value(input, 'slabs', 'a SKU needs at least one rate');
    }
    final sorted = [...input]
      ..sort((a, b) => a.minQtyMilli.compareTo(b.minQtyMilli));
    if (sorted.first.minQtyMilli != 0) {
      throw ArgumentError.value(
        input,
        'slabs',
        'the lowest slab must start at quantity 0 so every quantity has a rate',
      );
    }
    for (var i = 1; i < sorted.length; i++) {
      if (sorted[i].minQtyMilli == sorted[i - 1].minQtyMilli) {
        throw ArgumentError.value(
          input,
          'slabs',
          'two slabs start at the same quantity',
        );
      }
    }
    return List.unmodifiable(sorted);
  }

  bool get hasSlabs => slabs.length > 1;

  /// The slab that applies to [qtyMilli]: the highest whose minimum it reaches.
  /// The whole quantity is billed at this slab's rate.
  Slab slabFor(int qtyMilli) {
    var best = slabs.first;
    for (final s in slabs) {
      if (s.minQtyMilli <= qtyMilli) best = s;
    }
    return best;
  }

  /// The rate per unit that applies to [qtyMilli], in minor units.
  int rateFor(int qtyMilli) => slabFor(qtyMilli).ratePaise;

  String get normalised => normaliseName(name);

  Sku copyWith({
    String? name,
    String? localName,
    Unit? unit,
    List<Slab>? slabs,
    int? piecesPerBundle,
    bool clearPiecesPerBundle = false,
  }) =>
      Sku(
        id: id,
        name: name ?? this.name,
        localName: localName ?? this.localName,
        unit: unit ?? this.unit,
        slabs: slabs ?? this.slabs,
        piecesPerBundle:
            clearPiecesPerBundle ? null : (piecesPerBundle ?? this.piecesPerBundle),
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'name': name,
        if (localName.isNotEmpty) 'localName': localName,
        'unit': unit.code,
        'slabs': slabs.map((s) => s.toJson()).toList(),
        if (piecesPerBundle != null) 'piecesPerBundle': piecesPerBundle,
      };

  /// Reads a SKU back, or `null` if the record is unusable. A corrupt line is
  /// dropped rather than crashing the whole catalog.
  static Sku? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'];
    final name = raw['name'];
    if (id is! String || id.isEmpty) return null;
    if (name is! String || name.trim().isEmpty) return null;
    final rawSlabs = raw['slabs'];
    if (rawSlabs is! List || rawSlabs.isEmpty) return null;
    final slabs = <Slab>[];
    for (final s in rawSlabs) {
      final slab = Slab.fromJson(s);
      if (slab != null) slabs.add(slab);
    }
    if (slabs.isEmpty || slabs.every((s) => s.minQtyMilli != 0)) return null;
    final ppb = raw['piecesPerBundle'];
    try {
      return Sku(
        id: id,
        name: name,
        localName: raw['localName'] is String ? raw['localName'] as String : '',
        unit: Unit.fromCode(raw['unit'] as String?),
        slabs: slabs,
        piecesPerBundle: ppb is int && ppb > 0 ? ppb : null,
      );
    } on ArgumentError {
      return null;
    }
  }
}

/// The whole price list. Immutable; every change returns a new [Catalog].
class Catalog {
  const Catalog({this.skus = const <Sku>[]});

  static const Catalog empty = Catalog();

  final List<Sku> skus;

  Sku? byId(String id) {
    for (final s in skus) {
      if (s.id == id) return s;
    }
    return null;
  }

  /// SKUs whose name or local name contains [query], matched with case,
  /// spaces and punctuation removed, sorted by name. An empty query lists
  /// everything.
  List<Sku> search(String query) {
    final needle = normaliseName(query);
    final out = skus.where((s) {
      if (needle.isEmpty) return true;
      return s.normalised.contains(needle) ||
          normaliseName(s.localName).contains(needle);
    }).toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return out;
  }

  /// Other SKUs whose name normalises to the same string as [name] — the
  /// look-alikes that would otherwise split one item into two price lines.
  /// [excludeId] leaves the SKU being edited out of its own list.
  List<Sku> lookAlikes(String name, {String? excludeId}) {
    final key = normaliseName(name);
    if (key.isEmpty) return const <Sku>[];
    return skus
        .where((s) => s.id != excludeId && s.normalised == key)
        .toList();
  }

  Catalog withSku(Sku sku) {
    final next = skus.where((s) => s.id != sku.id).toList()..add(sku);
    return Catalog(skus: next);
  }

  Catalog withoutSku(String id) =>
      Catalog(skus: skus.where((s) => s.id != id).toList());

  Map<String, dynamic> toJson() =>
      <String, dynamic>{'skus': skus.map((s) => s.toJson()).toList()};

  static Catalog fromJson(Object? raw) {
    if (raw is! Map) return Catalog.empty;
    final skus = <Sku>[];
    final rawSkus = raw['skus'];
    if (rawSkus is List) {
      for (final item in rawSkus) {
        final s = Sku.fromJson(item);
        if (s != null && skus.every((x) => x.id != s.id)) skus.add(s);
      }
    }
    return Catalog(skus: skus);
  }
}
