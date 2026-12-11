import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../l10n/app_strings.dart';
import '../models/shopping_item.dart';
import '../providers/app_provider.dart';
import '../services/ingredient_parser.dart';
import '../services/unit_converter_service.dart';
import '../theme/chef_theme.dart';
import '../utils/formatters.dart';

enum _ShoppingGroupBy { department, recipe }

/// Экран списка покупок с умным сложением, группировкой по отделам/рецептам и быстрым вводом
class ShoppingListScreen extends StatefulWidget {
  final VoidCallback? onOpenDrawer;

  const ShoppingListScreen({super.key, this.onOpenDrawer});

  @override
  State<ShoppingListScreen> createState() => _ShoppingListScreenState();
}

class _ShoppingListScreenState extends State<ShoppingListScreen> {
  final _quickAddCtrl = TextEditingController();
  _ShoppingGroupBy _groupBy = _ShoppingGroupBy.department;

  @override
  void dispose() {
    _quickAddCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final s = AppStrings.forCode(provider.settings.localeCode);
    final cs = Theme.of(context).colorScheme;
    final items = provider.shoppingItems;
    final unchecked = items.where((e) => !e.isChecked).toList();
    final checked = items.where((e) => e.isChecked).toList();

    final grouped = <String, List<ShoppingItem>>{};
    for (final item in unchecked) {
      final key = _groupBy == _ShoppingGroupBy.department
          ? s.shoppingDepartmentLabel(item.category)
          : (item.recipeTitle ?? s.manuallyAdded);
      grouped.putIfAbsent(key, () => []).add(item);
    }

    return Scaffold(
      appBar: AppBar(
        leading: widget.onOpenDrawer != null
            ? IconButton(
                tooltip: s.menuTooltip,
                icon: const Icon(Icons.menu_rounded),
                onPressed: widget.onOpenDrawer,
              )
            : null,
        title: Text(s.shoppingListTitle(unchecked.length)),
        actions: [
          PopupMenuButton<_ShoppingGroupBy>(
            tooltip: s.groupingTooltip,
            icon: const Icon(Icons.workspaces_outline),
            onSelected: (v) => setState(() => _groupBy = v),
            itemBuilder: (_) => [
              CheckedPopupMenuItem(
                value: _ShoppingGroupBy.department,
                checked: _groupBy == _ShoppingGroupBy.department,
                child: Text(s.groupByDepartment),
              ),
              CheckedPopupMenuItem(
                value: _ShoppingGroupBy.recipe,
                checked: _groupBy == _ShoppingGroupBy.recipe,
                child: Text(s.groupByRecipe),
              ),
            ],
          ),
          IconButton(
            tooltip: s.shareListTooltip,
            icon: const Icon(Icons.share_outlined),
            onPressed: items.isEmpty ? null : () => _shareList(items, s),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 820),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _quickAddCtrl,
                        textInputAction: TextInputAction.done,
                        onSubmitted: (_) => _submitQuickAdd(provider),
                        decoration: InputDecoration(
                          hintText: s.quickAddShoppingHint,
                          prefixIcon: const Icon(
                            Icons.add_shopping_cart_rounded,
                            size: 20,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      height: 48,
                      child: FilledButton(
                        onPressed: () => _submitQuickAdd(provider),
                        child: Text(s.add),
                      ),
                    ),
                  ],
                ),
              ),

              Expanded(
                child: items.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(32),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.shopping_cart_outlined,
                                size: 56,
                                color: cs.outline,
                              ),
                              const SizedBox(height: 12),
                              Text(
                                s.shoppingEmptyTitle,
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              const SizedBox(height: 6),
                              Text(
                                s.shoppingEmptySubtitle,
                                textAlign: TextAlign.center,
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                      )
                    : ListView(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 110),
                        children: [
                          for (final group in grouped.entries) ...[
                            Padding(
                              padding: const EdgeInsets.fromLTRB(4, 10, 4, 6),
                              child: Text(
                                '${group.key.toUpperCase()} (${group.value.length})',
                                style: Theme.of(context)
                                    .textTheme
                                    .labelMedium
                                    ?.copyWith(
                                      color: cs.primary,
                                      letterSpacing: 0.5,
                                    ),
                              ),
                            ),
                            Card(
                              child: Column(
                                children: [
                                  for (var i = 0; i < group.value.length; i++) ...[
                                    if (i > 0) const Divider(height: 1),
                                    _buildItemTile(
                                      context,
                                      provider,
                                      group.value[i],
                                      s,
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],

                          if (checked.isNotEmpty) ...[
                            Padding(
                              padding: const EdgeInsets.fromLTRB(4, 18, 4, 6),
                              child: Row(
                                children: [
                                  Text(
                                    s.purchasedHeader(checked.length),
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelMedium
                                        ?.copyWith(color: cs.onSurfaceVariant),
                                  ),
                                  const Spacer(),
                                  TextButton.icon(
                                    onPressed: provider.clearCheckedShoppingItems,
                                    icon: const Icon(
                                      Icons.delete_sweep_outlined,
                                      size: 18,
                                    ),
                                    label: Text(s.clearChecked),
                                  ),
                                ],
                              ),
                            ),
                            Card(
                              child: Column(
                                children: [
                                  for (var i = 0; i < checked.length; i++) ...[
                                    if (i > 0) const Divider(height: 1),
                                    _buildItemTile(
                                        context, provider, checked[i], s),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildItemTile(
    BuildContext context,
    AppProvider provider,
    ShoppingItem item,
    AppStrings s,
  ) {
    final cs = Theme.of(context).colorScheme;
    final amountText = item.amount > 0
        ? ChefFormatters.formatAmount(
            item.amount,
            item.unit,
            localeCode: s.localeCode,
          )
        : ((item.unit == 'по вкусу' || item.unit.toLowerCase() == 'to taste')
            ? (s.isEn ? 'to taste' : 'по вкусу')
            : '');

    return Dismissible(
      key: ValueKey(item.id),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.symmetric(horizontal: 18),
        color: cs.errorContainer,
        child: Icon(Icons.delete_outline_rounded, color: cs.onErrorContainer),
      ),
      onDismissed: (_) {
        HapticFeedback.lightImpact();
        provider.removeShoppingItem(item.id);
        ScaffoldMessenger.of(context).clearSnackBars();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            persist: false,
            duration: const Duration(seconds: 4),
            behavior: SnackBarBehavior.floating,
            content: Text(s.shoppingDeletedSnack(item.name)),
            action: SnackBarAction(
              label: s.undo,
              onPressed: () => provider.restoreShoppingItem(item),
            ),
          ),
        );
      },
      child: ListTile(
        leading: Checkbox(
          value: item.isChecked,
          onChanged: (_) {
            HapticFeedback.selectionClick();
            provider.toggleShoppingItem(item.id);
          },
        ),
        title: Opacity(
          opacity: item.isChecked ? 0.5 : 1.0,
          child: Text(
            item.name,
            style: TextStyle(
              decoration: item.isChecked ? TextDecoration.lineThrough : null,
            ),
          ),
        ),
        subtitle: item.recipeTitle != null
            ? Text(
                '↳ ${item.recipeTitle}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall,
              )
            : null,
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (amountText.isNotEmpty)
              InkWell(
                onTap: () => _editItemAmount(context, provider, item, s),
                borderRadius: BorderRadius.circular(ChefTokens.radiusXs),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                  child: Text(
                    amountText,
                    style: ChefTextStyles.ingredientQty(
                      context,
                      color: item.isChecked ? cs.onSurfaceVariant : cs.onSurface,
                    ),
                  ),
                ),
              ),
            IconButton(
              tooltip: s.delete,
              icon: Icon(Icons.close_rounded,
                  size: 18, color: cs.onSurfaceVariant),
              onPressed: () {
                HapticFeedback.lightImpact();
                provider.removeShoppingItem(item.id);
                ScaffoldMessenger.of(context).clearSnackBars();
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    persist: false,
                    duration: const Duration(seconds: 4),
                    behavior: SnackBarBehavior.floating,
                    content: Text(s.shoppingDeletedSnack(item.name)),
                    action: SnackBarAction(
                      label: s.undo,
                      onPressed: () => provider.restoreShoppingItem(item),
                    ),
                  ),
                );
              },
            ),
          ],
        ),
        onTap: () {
          HapticFeedback.selectionClick();
          provider.toggleShoppingItem(item.id);
        },
      ),
    );
  }

  Future<void> _submitQuickAdd(AppProvider provider) async {
    final text = _quickAddCtrl.text.trim();
    if (text.isEmpty) return;
    final parsed = IngredientParser.parseLine(text);
    final localizedUnit = UnitConverterService.localizeUnit(
      parsed.unit,
      provider.settings.localeCode,
    );
    await provider.addShoppingItem(
      name: parsed.name,
      amount: parsed.amount,
      unit: localizedUnit,
    );
    _quickAddCtrl.clear();
  }

  Future<void> _editItemAmount(
    BuildContext context,
    AppProvider provider,
    ShoppingItem item,
    AppStrings s,
  ) async {
    final amtCtrl = TextEditingController(
      text: item.amount > 0 ? ChefFormatters.formatNumber(item.amount) : '',
    );
    final unitCtrl = TextEditingController(
      text: UnitConverterService.localizeUnit(item.unit, s.localeCode),
    );

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(item.name),
        content: Row(
          children: [
            Expanded(
              child: TextField(
                controller: amtCtrl,
                autofocus: true,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(labelText: s.amountLabel),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: unitCtrl,
                decoration: InputDecoration(labelText: s.unitLabel),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(s.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(s.save),
          ),
        ],
      ),
    );

    if (ok == true) {
      final parsed =
          double.tryParse(amtCtrl.text.trim().replaceAll(',', '.')) ?? 0;
      await provider.updateShoppingItemAmount(
        item.id,
        parsed,
        unitCtrl.text.trim().isEmpty ? item.unit : unitCtrl.text.trim(),
      );
    }
    amtCtrl.dispose();
    unitCtrl.dispose();
  }

  Future<void> _shareList(List<ShoppingItem> items, AppStrings s) async {
    final buf = StringBuffer(
      '${s.isEn ? 'Shopping list — ChefBook' : 'Список покупок — ChefBook'}\n\n',
    );
    for (final item in items) {
      final box = item.isChecked ? '[x]' : '[ ]';
      final amt = item.amount > 0
          ? ' — ${ChefFormatters.formatAmount(item.amount, item.unit, localeCode: s.localeCode)}'
          : '';
      buf.writeln('$box ${item.name}$amt');
    }
    final text = buf.toString();
    try {
      await SharePlus.instance.share(
        ShareParams(
          text: text,
          subject: s.isEn ? 'ChefBook Shopping List' : 'Список покупок ChefBook',
        ),
      );
    } catch (_) {
      await Clipboard.setData(ClipboardData(text: text));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(s.shoppingCopiedMsg)),
        );
      }
    }
  }
}
