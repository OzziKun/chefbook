import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/nutrition_database.dart';
import '../l10n/app_strings.dart';
import '../models/nutrition_info.dart';
import '../providers/app_provider.dart';
import '../theme/chef_theme.dart';
import '../utils/formatters.dart';

/// Встроенный справочник продуктов и КБЖУ (160+ позиций + пользовательские)
class NutritionDbScreen extends StatefulWidget {
  const NutritionDbScreen({super.key});

  @override
  State<NutritionDbScreen> createState() => _NutritionDbScreenState();
}

class _NutritionDbScreenState extends State<NutritionDbScreen> {
  String _query = '';
  String? _selectedCategory;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final s = AppStrings.forCode(provider.settings.localeCode);
    final sem = ChefSemanticColors.of(context);
    final results = provider.nutritionService.searchDatabase(
      _query,
      category: _selectedCategory,
    );
    final customMap = provider.nutritionService.customEntries;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          s.nutritionDbTitle(NutritionDatabase.allEntries.length + customMap.length),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openAddCustomProductDialog(context, provider, s),
        icon: const Icon(Icons.add_rounded),
        label: Text(s.customProductFab),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: TextField(
                  decoration: InputDecoration(
                    hintText: s.searchProductHint,
                    prefixIcon: const Icon(Icons.search_rounded),
                  ),
                  onChanged: (v) => setState(() => _query = v),
                ),
              ),
              SizedBox(
                height: 42,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(s.allCategory),
                        selected: _selectedCategory == null,
                        onSelected: (_) =>
                            setState(() => _selectedCategory = null),
                      ),
                    ),
                    for (final cat in NutritionDatabase.categories)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(cat),
                          selected: _selectedCategory == cat,
                          onSelected: (_) => setState(
                            () => _selectedCategory =
                                _selectedCategory == cat ? null : cat,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 100),
                  children: [
                    if (customMap.isNotEmpty && _selectedCategory == null) ...[
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Text(
                          s.myProductsHeader(customMap.length),
                          style:
                              Theme.of(context).textTheme.labelMedium?.copyWith(
                                    color: Theme.of(context).colorScheme.primary,
                                  ),
                        ),
                      ),
                      for (final entry in customMap.entries)
                        Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          child: ListTile(
                            title: Text(entry.key),
                            subtitle: Text(
                              '${s.per100g}: ${s.pShort} ${ChefFormatters.formatNumber(entry.value.protein)}${s.gUnit} · '
                              '${s.fShort} ${ChefFormatters.formatNumber(entry.value.fat)}${s.gUnit} · '
                              '${s.cShort} ${ChefFormatters.formatNumber(entry.value.carbs)}${s.gUnit}',
                            ),
                            trailing: Text(
                              '${entry.value.calories.round()} ${s.kcalUnit}',
                              style: ChefTextStyles.ingredientQty(
                                context,
                                color: sem.kcal,
                              ),
                            ),
                          ),
                        ),
                      const SizedBox(height: 8),
                    ],
                    for (final item in results)
                      Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item.canonicalName,
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleSmall,
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      item.category,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall,
                                    ),
                                    const SizedBox(height: 4),
                                    Wrap(
                                      spacing: 10,
                                      children: [
                                        Text(
                                          '${s.pShort} ${ChefFormatters.formatNumber(item.per100g.protein)} ${s.gUnit}',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: sem.protein,
                                            fontFeatures: ChefTextStyles.tabular,
                                          ),
                                        ),
                                        Text(
                                          '${s.fShort} ${ChefFormatters.formatNumber(item.per100g.fat)} ${s.gUnit}',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: sem.fat,
                                            fontFeatures: ChefTextStyles.tabular,
                                          ),
                                        ),
                                        Text(
                                          '${s.cShort} ${ChefFormatters.formatNumber(item.per100g.carbs)} ${s.gUnit}',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: sem.carbs,
                                            fontFeatures: ChefTextStyles.tabular,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    '${item.per100g.calories.round()} ${s.kcalUnit}',
                                    style: ChefTextStyles.ingredientQty(
                                      context,
                                      color: sem.kcal,
                                    ),
                                  ),
                                  Text(
                                    s.per100g.toLowerCase(),
                                    style:
                                        Theme.of(context).textTheme.labelSmall,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openAddCustomProductDialog(
    BuildContext context,
    AppProvider provider,
    AppStrings s,
  ) async {
    final nameCtrl = TextEditingController();
    final kcalCtrl = TextEditingController();
    final pCtrl = TextEditingController();
    final fCtrl = TextEditingController();
    final cCtrl = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.addCustomProductTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              autofocus: true,
              decoration: InputDecoration(labelText: s.productNameLabel),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: kcalCtrl,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(labelText: s.caloriesKcalLabel),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: pCtrl,
                    keyboardType: TextInputType.number,
                    decoration:
                        InputDecoration(labelText: '${s.pShort} (${s.gUnit})'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: fCtrl,
                    keyboardType: TextInputType.number,
                    decoration:
                        InputDecoration(labelText: '${s.fShort} (${s.gUnit})'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: cCtrl,
                    keyboardType: TextInputType.number,
                    decoration:
                        InputDecoration(labelText: '${s.cShort} (${s.gUnit})'),
                  ),
                ),
              ],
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

    if (ok == true && nameCtrl.text.trim().isNotEmpty) {
      double p(TextEditingController c) =>
          double.tryParse(c.text.trim().replaceAll(',', '.')) ?? 0;
      await provider.saveCustomNutritionEntry(
        nameCtrl.text.trim(),
        NutritionInfo(
          calories: p(kcalCtrl),
          protein: p(pCtrl),
          fat: p(fCtrl),
          carbs: p(cCtrl),
        ),
      );
    }
    nameCtrl.dispose();
    kcalCtrl.dispose();
    pCtrl.dispose();
    fCtrl.dispose();
    cCtrl.dispose();
  }
}
