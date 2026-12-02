import 'dart:ui' show Tristate;
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:pantrypal/models/pantry_item.dart';
import 'package:pantrypal/models/unit.dart';
import 'package:pantrypal/screens/app_shell.dart';
import 'package:pantrypal/screens/shopping_screen.dart';
import 'package:pantrypal/state/pantry_store.dart';
import 'package:pantrypal/state/shopping_store.dart';
import 'package:pantrypal/ui/app_nav_bar.dart';
import 'package:pantrypal/widgets/quantity_field.dart';
import '../helpers.dart';
import '../state/pantry_store_test.dart' show FakeDb, FakeNotifs;
import '../state/shopping_store_test.dart' show FakeShoppingDb;

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('all tabs remain usable at 320px and double text size', (t) async {
    await t.binding.setSurfaceSize(const Size(320, 800));
    t.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(() async {
      await t.binding.setSurfaceSize(null);
      t.platformDispatcher.clearTextScaleFactorTestValue();
    });
    final semantics = t.ensureSemantics();
    final pantry = PantryStore(FakeDb(), FakeNotifs());
    await pantry.add(PantryItem(name: 'Spinach', quantity: 200, unit: Unit.g));
    await pantry.add(PantryItem(name: 'Eggs', quantity: 6));
    await t.pumpWidget(MultiProvider(providers: [
      ChangeNotifierProvider.value(value: pantry),
      ChangeNotifierProvider(create: (_) => ShoppingStore(FakeShoppingDb())),
    ], child: testApp(const AppShell())));
    await t.pumpAndSettle();
    for (final label in ['Pantry', 'Recipes', 'Shopping']) {
      final nav = find.descendant(of: find.byType(AppNavBar), matching: find.text(label));
      await t.tap(nav);
      await t.pumpAndSettle();
      expect(t.takeException(), isNull, reason: label);
      final node = t.getSemantics(find.bySemanticsLabel(label).last);
      expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
      expect(node.getSemanticsData().flagsCollection.isSelected, Tristate.isTrue);
    }
    final tabs = t.widgetList<Semantics>(find.descendant(of: find.byType(AppNavBar),
      matching: find.byWidgetPredicate((w) => w is Semantics && w.properties.sortKey is OrdinalSortKey)));
    expect(tabs.map((w) => (w.properties.sortKey! as OrdinalSortKey).order), [0, 1, 2]);
    semantics.dispose();
  });

  testWidgets('quantity buttons have labelled 48px targets', (t) async {
    final semantics = t.ensureSemantics();
    await t.pumpWidget(testApp(Scaffold(body: QuantityStepper(quantity: 2, unit: Unit.count, onChanged: (_, __) {}))));
    for (final icon in [Icons.remove_circle_outline, Icons.add_circle_outline]) {
      final button = find.ancestor(of: find.byIcon(icon), matching: find.byType(IconButton));
      expect(t.getSize(button).width, greaterThanOrEqualTo(48));
      expect(t.getSize(button).height, greaterThanOrEqualTo(48));
      expect(t.widget<IconButton>(button).tooltip, isNotEmpty);
    }
    await expectLater(t, meetsGuideline(androidTapTargetGuideline));
    await expectLater(t, meetsGuideline(labeledTapTargetGuideline));
    semantics.dispose();
  });

  testWidgets('shopping deletion has a labelled button and Undo restores checked state', (t) async {
    final shop = ShoppingStore(FakeShoppingDb());
    await shop.addAll(['Milk']);
    await shop.toggle(shop.items.single);
    await t.pumpWidget(ChangeNotifierProvider.value(value: shop, child: testApp(const ShoppingScreen())));
    await t.tap(find.byTooltip('Remove'));
    await t.pumpAndSettle();
    expect(shop.items, isEmpty);
    await t.tap(find.text('Undo'));
    await t.pumpAndSettle();
    expect(shop.items.single.name, 'Milk');
    expect(shop.items.single.checked, isTrue);
    expect(find.byTooltip('Add item'), findsOneWidget);
  });
}
