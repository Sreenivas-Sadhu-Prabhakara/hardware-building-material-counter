import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hardware_counter/data/app_state.dart';
import 'package:hardware_counter/data/shop_repository.dart';
import 'package:hardware_counter/domain/catalog.dart';
import 'package:hardware_counter/domain/instruments.dart';
import 'package:hardware_counter/domain/units.dart';
import 'package:hardware_counter/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Pumps the real app on a small phone over a shop held in device storage.
/// Returns the state so a test can read the register after a UI action.
Future<AppState> pumpApp(WidgetTester tester, {double textScale = 1.0}) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1.0;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

  SharedPreferences.setMockInitialValues(<String, Object>{});
  final state = AppState(ShopRepository(await SharedPreferences.getInstance()));
  await tester.pumpWidget(CounterApp(state: state));
  await tester.pumpAndSettle();
  return state;
}

Sku _nails() => Sku(
      id: 'n',
      name: 'Wire nails',
      localName: 'keel',
      unit: Unit.kg,
      slabs: const [Slab(minQtyMilli: 0, ratePaise: 8000)], // ₹80/kg
    );

void main() {
  testWidgets('the counter invites the first item on an empty shop',
      (tester) async {
    await pumpApp(tester);
    expect(find.text('Counter'), findsWidgets);
    expect(find.text('The price list is empty'), findsOneWidget);
  });

  testWidgets('every screen opens with content and no overflow',
      (tester) async {
    final state = await pumpApp(tester);
    state.addSku(
        name: 'PVC pipe', unit: Unit.metre, slabs: const [
      Slab(minQtyMilli: 0, ratePaise: 4500)
    ]);
    state.addInstrument(
        name: 'Front balance',
        kind: InstrumentKind.counterMachine,
        lastVerified: DateTime(2024, 1, 1)); // overdue -> loud
    // Seed one recorded bill so the register and receipt have content.
    final sku = state.catalog.skus.first;
    state.addLine(sku: sku, qtyMilli: 3000);
    state.finaliseBill(note: 'Ramesh');
    await tester.pumpAndSettle();

    for (final tab in ['Items', 'Register', 'Measures', 'Settings', 'Counter']) {
      await tester.tap(find.text(tab).last);
      await tester.pumpAndSettle();
    }
    // Open the register's receipt.
    await tester.tap(find.text('Register').last);
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Bill 1'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Bill no. 1'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a bill is recorded only when it is finalised, and the total '
      'matches the hand calc', (tester) async {
    final state = await pumpApp(tester);
    state.addSku(
        name: _nails().name,
        localName: _nails().localName,
        unit: Unit.kg,
        slabs: _nails().slabs);
    await tester.pumpAndSettle();

    // Add a line through the picker and the line editor.
    await tester.tap(find.text('Add item'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Wire nails'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, '2.5'); // 2.5 kg
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add to bill'));
    await tester.pumpAndSettle();

    // 2.5 kg x ₹80 = ₹200. On the bill, not yet in the register.
    expect(find.textContaining('₹200'), findsWidgets);
    expect(state.register.bills, isEmpty);

    await tester.tap(find.textContaining('Finalise ·'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Finalise'));
    await tester.pumpAndSettle();

    expect(state.register.bills, hasLength(1));
    expect(state.register.grandTotal, 20000); // ₹200.00 in paise
    expect(find.textContaining('Bill no. 1 recorded'), findsOneWidget);

    // The register shows the same total.
    await tester.tap(find.text('Register').last);
    await tester.pumpAndSettle();
    expect(find.textContaining('₹200'), findsWidgets);
  });

  testWidgets('a wrong amount is refused with a message, not billed',
      (tester) async {
    final state = await pumpApp(tester);
    state.addSku(name: 'Hinge', unit: Unit.piece, slabs: const [
      Slab(minQtyMilli: 0, ratePaise: 3500)
    ]);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add item'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hinge'));
    await tester.pumpAndSettle();

    // A piece sold whole: a fraction must be refused, not rounded.
    await tester.enterText(find.byType(TextField).first, '2.5');
    await tester.pumpAndSettle();
    expect(find.textContaining('whole'), findsOneWidget);
    final add = find.widgetWithText(FilledButton, 'Add to bill');
    expect(tester.widget<FilledButton>(add).onPressed, isNull);
    expect(state.draft.isEmpty, isTrue);
  });

  testWidgets('the app runs the same at text scale 1.3 with no overflow',
      (tester) async {
    final state = await pumpApp(tester, textScale: 1.3);
    state.addSku(name: 'Cement', unit: Unit.bundle, slabs: const [
      Slab(minQtyMilli: 0, ratePaise: 40000)
    ], piecesPerBundle: 1);
    state.addInstrument(
        name: 'Beam scale',
        kind: InstrumentKind.beamScale,
        lastVerified: DateTime(2026, 6, 1));
    await tester.pumpAndSettle();
    for (final tab in ['Items', 'Register', 'Measures', 'Settings', 'Counter']) {
      await tester.tap(find.text(tab).last);
      await tester.pumpAndSettle();
    }
    expect(tester.takeException(), isNull);
  });
}
