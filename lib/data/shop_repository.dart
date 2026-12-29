import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/catalog.dart';
import '../domain/instruments.dart';
import '../domain/money.dart';
import '../domain/register.dart';

/// Everything the shop keeps on this device: its currency and name, the price
/// list, the sales register and the list of weights and measures. One JSON
/// document under one versioned key — a few thousand lines at most, which a
/// person could read with their own eyes, and which needs no database engine.
///
/// There is no server and no sync. Nothing here opens a socket.
class ShopData {
  const ShopData({
    this.currency = Currency.inr,
    this.shopName = '',
    this.catalog = Catalog.empty,
    this.register = Register.empty,
    this.instruments = InstrumentRegister.empty,
  });

  static const ShopData empty = ShopData();

  final Currency currency;
  final String shopName;
  final Catalog catalog;
  final Register register;
  final InstrumentRegister instruments;

  ShopData copyWith({
    Currency? currency,
    String? shopName,
    Catalog? catalog,
    Register? register,
    InstrumentRegister? instruments,
  }) =>
      ShopData(
        currency: currency ?? this.currency,
        shopName: shopName ?? this.shopName,
        catalog: catalog ?? this.catalog,
        register: register ?? this.register,
        instruments: instruments ?? this.instruments,
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'version': 1,
        'currency': currency.code,
        if (shopName.isNotEmpty) 'shopName': shopName,
        'catalog': catalog.toJson(),
        'register': register.toJson(),
        'instruments': instruments.toJson(),
      };

  static ShopData fromJson(Map<Object?, Object?> raw) {
    final shopName = raw['shopName'];
    return ShopData(
      currency: Currency.fromCode(raw['currency'] as String?),
      shopName: shopName is String ? shopName : '',
      catalog: Catalog.fromJson(raw['catalog']),
      register: Register.fromJson(raw['register']),
      instruments: InstrumentRegister.fromJson(raw['instruments']),
    );
  }
}

/// The outcome of opening the stored data.
///
/// A missing document is a fresh start. A document that is present but cannot
/// be read — truncated, corrupt, not even a JSON object — is reported as
/// [damaged] so the app can say so loudly and **refuse to overwrite it**,
/// rather than silently showing an empty shop (and then saving that emptiness
/// over whatever was there).
class LoadResult {
  const LoadResult._(this.data, this.damaged);

  const LoadResult.fresh() : this._(ShopData.empty, false);
  const LoadResult.ok(ShopData data) : this._(data, false);
  const LoadResult.damaged() : this._(ShopData.empty, true);

  final ShopData data;
  final bool damaged;
}

/// Reads and writes [ShopData] to the device's own key/value store.
class ShopRepository {
  ShopRepository(SharedPreferences prefs) : _prefs = prefs;

  /// For a device that will not hand over storage. The app still runs and
  /// still adds up; it just cannot keep anything, and says so.
  ShopRepository.unavailable() : _prefs = null;

  static const String storageKey = 'hardwarecounter.shop.v1';

  final SharedPreferences? _prefs;

  bool get isPersistent => _prefs != null;

  LoadResult load() {
    final raw = _prefs?.getString(storageKey);
    if (raw == null || raw.isEmpty) return const LoadResult.fresh();
    Object? decoded;
    try {
      decoded = jsonDecode(raw);
    } on FormatException {
      return const LoadResult.damaged();
    }
    if (decoded is! Map || decoded['version'] is! int) {
      return const LoadResult.damaged();
    }
    return LoadResult.ok(ShopData.fromJson(decoded.cast<Object?, Object?>()));
  }

  /// Writes the whole document. Returns false if storage refused it. The
  /// write only happens after [jsonEncode] succeeds, so a half-encoded string
  /// is never stored.
  Future<bool> save(ShopData data) async {
    final prefs = _prefs;
    if (prefs == null) return false;
    final text = jsonEncode(data.toJson());
    return prefs.setString(storageKey, text);
  }

  Future<bool> clear() async => await _prefs?.remove(storageKey) ?? true;
}
