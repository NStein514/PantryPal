import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pantrypal/models/pantry_item.dart';
import 'package:pantrypal/models/recipe.dart';
import 'package:pantrypal/models/unit.dart';
import 'package:pantrypal/services/recipe_readiness.dart';
import 'package:pantrypal/widgets/recipe_readiness_summary.dart';
import '../helpers.dart';

void main() {
  testWidgets('compact cards retain status while details stay on the recipe screen', (t) async {
    const recipe = Recipe(title: 'Eggs', servings: 2, ingredients: [RecipeIngredient(name: 'Eggs', amount: 2)]);
    final readiness = RecipeReadiness(recipe, [PantryItem(id: 1, name: 'Eggs', quantity: 4)]);
    await t.pumpWidget(testApp(Scaffold(body: RecipeReadinessSummary(recipe: recipe, readiness: readiness, compact: true))));
    expect(find.text('Ready to cook'), findsOneWidget);
    expect(find.textContaining('Servings covered'), findsNothing);
    expect(find.textContaining('Uses ingredients'), findsNothing);
  });

  testWidgets('explains readiness, servings and tomorrow expiry in a narrow layout', (t) async {
    const recipe = Recipe(title: 'Spinach', servings: 2, ingredients: [
      RecipeIngredient(name: 'Spinach', amount: 200, unit: Unit.g),
    ]);
    final readiness = RecipeReadiness(recipe, [
      PantryItem(id: 1, name: 'Spinach', quantity: 200, unit: Unit.g, expiry: DateTime(2030, 5, 11)),
    ], now: DateTime(2030, 5, 10));
    await t.pumpWidget(testApp(Scaffold(body: SizedBox(width: 280,
      child: RecipeReadinessSummary(recipe: recipe, readiness: readiness)))));
    expect(find.text('Ready to cook'), findsOneWidget);
    expect(find.textContaining('Servings covered: 2'), findsOneWidget);
    expect(find.text('Uses Spinach expiring tomorrow.'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
