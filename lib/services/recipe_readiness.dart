import '../models/pantry_item.dart';
import '../models/recipe.dart';
import 'meal_shopping.dart';
import 'recipe_planner.dart';

/// Live assessment of the recipe's listed amounts (already sized for its servings).
/// Shopping-list entries are purchases, never pantry inventory.
class RecipeReadiness {
  RecipeReadiness(Recipe recipe, List<PantryItem> pantry, {DateTime? now}) {
    final clock = now ?? DateTime.now();
    final available = pantry.where((p) => p.quantity > 0).toList();
    purchases = shoppingForPlan([recipe], available);
    final check = checkPantry(recipe, available);
    matchedIngredients = check.have.length;
    uncertain = recipe.ingredients.isEmpty || check.have.entries.any((e) {
      final i = e.key, p = e.value;
      return i.amount == null || !(i.unit?.canConvertTo(p.unit) ?? (i.unitText == null && p.unit.isCount));
    });
    final used = check.have.values.toSet().where((p) => p.expiry != null).toList()
      ..sort((a, b) => a.expiry!.compareTo(b.expiry!));
    expired = used.any((p) => daysUntil(p, clock) < 0);
    urgent = used.where((p) => daysUntil(p, clock) >= 0 && daysUntil(p, clock) <= 3).toList();
    assessedAt = clock;
  }

  late final int matchedIngredients;
  late final List<ShoppingNeed> purchases;
  late final bool uncertain;
  late final bool expired;
  late final List<PantryItem> urgent;
  late final DateTime assessedAt;
  bool get ready => purchases.isEmpty && !uncertain && !expired;

  static int daysUntil(PantryItem p, DateTime now) =>
      DateTime.utc(p.expiry!.year, p.expiry!.month, p.expiry!.day)
          .difference(DateTime.utc(now.year, now.month, now.day)).inDays;
}
