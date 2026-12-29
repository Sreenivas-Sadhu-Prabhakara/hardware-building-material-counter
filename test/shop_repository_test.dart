import 'package:flutter_test/flutter_test.dart';
import 'package:hardware_counter/data/shop_repository.dart';
import 'package:hardware_counter/domain/catalog.dart';
import 'package:hardware_counter/domain/instruments.dart';
import 'package:hardware_counter/domain/money.dart';
import 'package:hardware_counter/domain/units.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  ShopData sample() => ShopData(
        currency: Currency.php,
        shopName: 'Sari Hardware',
        catalog: Catalog.empty.withSku(Sku(
          id: 's',
          name: 'nails',
          unit: Unit.kg,
          slabs: const [Slab(minQtyMilli: 0, ratePaise: 8000)],
        )),
        instruments: InstrumentRegister.empty.withInstrument(Instrument(
          id: 'i',
          name: 'scale',
          kind: InstrumentKind.counterMachine,
          lastVerified: DateTime(2026, 1, 1),
        )),
      );

  test('shop data round-trips through json', () {
    final back = ShopData.fromJson(sample().toJson());
    expect(back.currency, Currency.php);
    expect(back.shopName, 'Sari Hardware');
    expect(back.catalog.skus.single.name, 'nails');
    expect(back.instruments.instruments.single.kind,
        InstrumentKind.counterMachine);
  });

  test('a missing document opens as a fresh, undamaged shop', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final repo = ShopRepository(await SharedPreferences.getInstance());
    final result = repo.load();
    expect(result.damaged, isFalse);
    expect(result.data.catalog.skus, isEmpty);
  });

  test('a valid document loads', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final repo = ShopRepository(await SharedPreferences.getInstance());
    await repo.save(sample());
    final result = repo.load();
    expect(result.damaged, isFalse);
    expect(result.data.shopName, 'Sari Hardware');
  });

  test('a corrupt document is reported damaged, not read as empty', () async {
    // Mislead-risk: a truncated file opens as "no sales", reading as all-clear.
    SharedPreferences.setMockInitialValues(<String, Object>{
      ShopRepository.storageKey: '{"version":1,"catalog":{"sk', // cut off
    });
    final repo = ShopRepository(await SharedPreferences.getInstance());
    final result = repo.load();
    expect(result.damaged, isTrue);
  });

  test('a document that is not even a JSON object is damaged', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      ShopRepository.storageKey: '42',
    });
    final repo = ShopRepository(await SharedPreferences.getInstance());
    expect(repo.load().damaged, isTrue);
  });

  test('a JSON object with no version tag is damaged', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      ShopRepository.storageKey: '{"catalog":{}}',
    });
    final repo = ShopRepository(await SharedPreferences.getInstance());
    expect(repo.load().damaged, isTrue);
  });
}
