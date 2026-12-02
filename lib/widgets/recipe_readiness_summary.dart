import 'package:flutter/material.dart';
import '../l10n/l10n.dart';
import '../models/recipe.dart';
import '../services/recipe_readiness.dart';

class RecipeReadinessSummary extends StatelessWidget {
  const RecipeReadinessSummary({super.key, required this.recipe, required this.readiness, this.compact = false});
  final bool compact;
  final Recipe recipe;
  final RecipeReadiness readiness;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final status = readiness.expired ? l.readinessCheckExpiry
        : readiness.purchases.isNotEmpty ? l.readinessPurchases(readiness.purchases.length)
        : readiness.uncertain ? l.readinessCheckAmounts : l.readinessReady;
    if (compact) return Text(status, style: Theme.of(context).textTheme.labelLarge);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(status, style: Theme.of(context).textTheme.labelLarge),
      if (readiness.ready)
        Text(recipe.servings == null ? l.readinessAmountsCovered : l.readinessServings(recipe.servings!)),
      if (readiness.purchases.isNotEmpty)
        Text(readiness.purchases.map((p) => p.label).join(' · ')),
      if (readiness.uncertain && readiness.purchases.isNotEmpty) Text(l.readinessCheckAmounts),
      if (readiness.urgent.isNotEmpty) ...[
        for (final p in readiness.urgent.take(2))
          Text(switch (RecipeReadiness.daysUntil(p, readiness.assessedAt)) {
            0 => l.readinessUsesToday(p.name),
            1 => l.readinessUsesTomorrow(p.name),
            final days => l.readinessUsesDays(p.name, days),
          }),
      ] else if (readiness.matchedIngredients > 0) Text(l.readinessUsesPantry),
    ]);
  }
}
