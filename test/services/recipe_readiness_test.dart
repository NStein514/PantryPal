import 'package:flutter_test/flutter_test.dart';
import 'package:pantrypal/models/pantry_item.dart';
import 'package:pantrypal/models/recipe.dart';
import 'package:pantrypal/models/unit.dart';
import 'package:pantrypal/services/recipe_readiness.dart';
import 'package:pantrypal/services/meal_shopping.dart';
import 'package:pantrypal/services/recipe_planner.dart';

void main() {
  final now = DateTime(2030, 5, 10);
  final pantry = [
    PantryItem(id: 1, name: 'Spinach', quantity: 200, unit: Unit.g, expiry: DateTime(2030, 5, 11)),
    PantryItem(id: 2, name: 'Milk', quantity: 1, unit: Unit.l, expiry: DateTime(2030, 5, 13)),
    PantryItem(id: 3, name: 'Eggs', quantity: 4),
  ];
  test('ready meal covers servings and identifies the most urgent food first', () {
    const recipe = Recipe(title: 'Spinach eggs', servings: 2, ingredients: [
      RecipeIngredient(name: 'Eggs', amount: 2),
      RecipeIngredient(name: 'Spinach', amount: 0.2, unit: Unit.kg),
      RecipeIngredient(name: 'Milk', amount: 100, unit: Unit.ml),
      RecipeIngredient(name: 'Oil', staple: true),
    ]);
    final result = RecipeReadiness(recipe, pantry, now: now);
    expect(result.ready, isTrue);
    expect(result.matchedIngredients, 3);
    expect(result.urgent.map((p) => p.name), ['Spinach', 'Milk']);
    expect(RecipeReadiness.daysUntil(result.urgent.first, now), 1);
    expect(shoppingForPlan([recipe], pantry), isEmpty);
    expect(planDeductions(recipe, pantry).every((d) => d.known && d.amount <= d.item.quantity), isTrue);
  });
  test('repeated ingredient lines reserve stock and report only the shortfall', () {
    const recipe = Recipe(title: 'Milk pudding', servings: 4, ingredients: [
      RecipeIngredient(name: 'Milk', amount: 750, unit: Unit.ml),
      RecipeIngredient(name: 'Milk', amount: 0.5, unit: Unit.l),
      RecipeIngredient(name: 'Berries', amount: 200, unit: Unit.g),
    ]);
    final result = RecipeReadiness(recipe, pantry, now: now);
    expect(result.ready, isFalse);
    expect(result.purchases.map((n) => n.label), ['Milk 0.25 L', 'Berries 200 g']);
    expect(planDeductions(recipe, pantry).single.amount, 1);
  });
  test('unknown quantities and incompatible units never claim readiness', () {
    for (final ingredient in [
      const RecipeIngredient(name: 'Milk'),
      const RecipeIngredient(name: 'Milk', amount: 2, unitText: 'cups'),
      const RecipeIngredient(name: 'Milk', amount: 100, unit: Unit.g),
    ]) {
      final result = RecipeReadiness(Recipe(title: 'Soup', ingredients: [ingredient]), pantry, now: now);
      expect(result.ready, isFalse);
      expect(result.uncertain, isTrue);
    }
  });
  test('empty stock, stale saved recipes and an empty recipe cannot be ready', () {
    const recipe = Recipe(title: 'Eggs', ingredients: [RecipeIngredient(name: 'Eggs', amount: 2)]);
    expect(RecipeReadiness(recipe, [pantry.last.copyWith(quantity: 0)], now: now).purchases, hasLength(1));
    final expired = RecipeReadiness(recipe, [pantry.last.copyWith(expiry: DateTime(2030, 5, 9))], now: now);
    expect(expired.ready, isFalse);
    expect(expired.expired, isTrue);
    expect(expired.urgent, isEmpty);
    expect(RecipeReadiness(const Recipe(title: 'Empty', ingredients: []), pantry).ready, isFalse);
  });
}
