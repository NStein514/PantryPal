import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../l10n/l10n.dart';
import '../models/pantry_item.dart';
import '../models/shopping_item.dart';
import '../models/quick_list.dart';
import '../state/pantry_store.dart';
import '../state/shopping_store.dart';
import '../ui/layout.dart';

class ShoppingScreen extends StatefulWidget {
  const ShoppingScreen({super.key});
  @override
  State<ShoppingScreen> createState() => _ShoppingScreenState();
}

class _ShoppingScreenState extends State<ShoppingScreen> {
  final _input = TextEditingController();
  // Swiped away, waiting for the store to reload: a dismissed Dismissible must leave the tree at once.
  final _hidden = <int>{};
  final _versions = <int, int>{};

  void _message(String text, {SnackBarAction? action}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text), action: action));
  }

  Future<void> _submit() async {
    final text = _input.text.trim();
    if (text.isEmpty) return;
    final l = context.l10n;
    try {
      final count = await context.read<ShoppingStore>().addAll([text]);
      if (!mounted) return;
      _input.clear();
      _message(count == 0 ? l.alreadyOnList(text) : l.addedToList(text));
    } catch (_) {
      _message(l.changeFailed);
    }
  }

  Future<void> _remove(ShoppingStore shop, ShoppingItem item) async {
    final l = context.l10n;
    setState(() => _hidden.add(item.id!));
    try {
      await shop.remove(item);
      _message(l.removedItem(item.name), action: SnackBarAction(label: l.undo, onPressed: () async {
        try {
          await shop.restore([item], replace: false);
        } catch (_) {
          _message(l.changeFailed);
        }
      }));
    } catch (_) {
      if (mounted) {
        setState(() {
          _hidden.remove(item.id);
          _versions[item.id!] = (_versions[item.id!] ?? 0) + 1;
        });
      }
      _message(l.changeFailed);
    }
  }

  Future<void> _moveToPantry() async {
    final shop = context.read<ShoppingStore>();
    final pantry = context.read<PantryStore>();
    final l = context.l10n;
    final bought = shop.checked;
    // "Milk 500 ml" (e.g. from the week's shopping) arrives as 500 ml of milk, filed under its category.
    final known = {for (final i in pantry.items) i.name.trim().toLowerCase(): i};
    for (final i in bought) {
      final drafts = parseQuickList(i.name); // "salt, pepper" is two items
      for (final item in drafts.isEmpty ? [PantryItem(name: i.name)] : [for (final d in drafts) d.toItem()]) {
        final existing = known[item.name.trim().toLowerCase()];
        await pantry.add(existing == null ? item : item.copyWith(category: existing.category));
      }
    }
    await shop.clearChecked();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l.movedToPantry(bought.length))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final shop = context.watch<ShoppingStore>();
    final l = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l.shoppingList), actions: [
        if (shop.checked.isNotEmpty) TextButton(onPressed: _moveToPantry, child: Text(l.toPantry)),
      ]),
      body: ReadableWidth(child: Column(children: [
        Expanded(
          child: shop.items.isEmpty
              ? Center(child: Text(l.listEmpty))
              : ListView(children: [
                  for (final i in shop.items.where((i) => !_hidden.contains(i.id)))
                    Dismissible(
                      key: ValueKey('${i.id}:${_versions[i.id] ?? 0}'),
                      background: Container(color: Theme.of(context).colorScheme.errorContainer),
                      onDismissed: (_) => _remove(shop, i),
                      child: CheckboxListTile(
                        secondary: IconButton(tooltip: l.remove, icon: const Icon(Icons.delete_outline),
                            onPressed: () => _remove(shop, i)),
                        value: i.checked,
                        onChanged: (_) => shop.toggle(i),
                        title: Text(i.name, style: i.checked ? const TextStyle(decoration: TextDecoration.lineThrough) : null),
                      ),
                    ),
                ]),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              controller: _input,
              onSubmitted: (_) => _submit(),
              decoration: InputDecoration(
                labelText: l.addItemHint,
                border: const OutlineInputBorder(),
                suffixIcon: IconButton(tooltip: l.addItemHint, icon: const Icon(Icons.add), onPressed: _submit),
              ),
            ),
          ),
        ),
      ])),
    );
  }
}
