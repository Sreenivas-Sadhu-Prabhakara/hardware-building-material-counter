import 'package:flutter_test/flutter_test.dart';
import 'package:hardware_counter/domain/catalog.dart';
import 'package:hardware_counter/domain/units.dart';

Sku _nails() => Sku(
      id: 'n',
      name: 'Wire nails 2 inch',
      localName: 'keel',
      unit: Unit.kg,
      slabs: const [
        Slab(minQtyMilli: 0, ratePaise: 12000), // ₹120/kg
        Slab(minQtyMilli: 10000, ratePaise: 11000), // 10 kg+ : ₹110
        Slab(minQtyMilli: 50000, ratePaise: 10000), // 50 kg+ : ₹100
      ],
    );

void main() {
  group('slab rate is an all-units slab, picked by the quantity', () {
    // Mislead-risk: the whole quantity is billed at one slab's rate, but the
    // user might expect a tax-style marginal split, or the wrong slab at the
    // exact boundary. The applied slab is returned so the bill can show it.
    final nails = _nails();

    test('below the first break uses the base rate', () {
      expect(nails.rateFor(5000), 12000); // 5 kg -> ₹120
    });

    test('exactly at a break takes the higher slab (inclusive)', () {
      expect(nails.rateFor(10000), 11000); // 10 kg -> ₹110
      expect(nails.rateFor(50000), 10000); // 50 kg -> ₹100
    });

    test('above a break uses that slab for the whole quantity', () {
      expect(nails.rateFor(60000), 10000); // 60 kg all at ₹100
      final slab = nails.slabFor(60000);
      expect(slab.minQtyMilli, 50000);
    });

    test('just below a break stays on the lower slab', () {
      expect(nails.rateFor(9999), 12000);
      expect(nails.rateFor(49999), 11000);
    });
  });

  test('a SKU must have a base slab starting at zero', () {
    expect(
      () => Sku(
        id: 'x',
        name: 'bad',
        unit: Unit.piece,
        slabs: const [Slab(minQtyMilli: 10000, ratePaise: 100)],
      ),
      throwsArgumentError,
    );
  });

  group('search and duplicates match with case, space, punctuation folded', () {
    // Mislead-risk: "G.I. pipe" and "GI pipe" become two SKUs, or a search
    // misses one, so staff bill the wrong line or make a silent duplicate.
    final catalog = Catalog.empty
        .withSku(Sku(
            id: 'a',
            name: 'G.I. Pipe 1/2',
            unit: Unit.metre,
            slabs: const [Slab(minQtyMilli: 0, ratePaise: 4500)]))
        .withSku(_nails());

    test('search folds punctuation and spacing', () {
      expect(catalog.search('gi pipe').map((s) => s.id), contains('a'));
      expect(catalog.search('GIPIPE').map((s) => s.id), contains('a'));
      expect(catalog.search('keel').map((s) => s.id), contains('n'));
    });

    test('an empty query lists everything', () {
      expect(catalog.search('').length, 2);
    });

    test('a look-alike name is reported, not silently added', () {
      final clash = catalog.lookAlikes('g i pipe  1 / 2');
      expect(clash, isNotEmpty);
      expect(clash.first.id, 'a');
    });

    test('a genuinely new name has no look-alike', () {
      expect(catalog.lookAlikes('cement bag'), isEmpty);
    });
  });

  test('json round-trips a SKU with slabs and a bundle size', () {
    final sku = Sku(
      id: 'w',
      name: 'Copper wire 1.5 sqmm',
      unit: Unit.bundle,
      slabs: const [Slab(minQtyMilli: 0, ratePaise: 180000)],
      piecesPerBundle: 90,
    );
    final back = Sku.fromJson(sku.toJson());
    expect(back, isNotNull);
    expect(back!.name, sku.name);
    expect(back.unit, Unit.bundle);
    expect(back.piecesPerBundle, 90);
    expect(back.rateFor(1000), 180000);
  });
}
