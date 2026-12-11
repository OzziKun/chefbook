import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../l10n/app_strings.dart';
import '../models/app_settings.dart';
import '../models/recipe.dart';
import '../providers/app_provider.dart';
import '../theme/chef_theme.dart';
import '../utils/formatters.dart';
import '../utils/icon_mapper.dart';
import '../widgets/recipe_cards.dart';
import 'history_screen.dart';
import 'recipe_detail_screen.dart';

/// Главный экран каталога рецептов и заготовок
class RecipesScreen extends StatefulWidget {
  final VoidCallback? onOpenDrawer;
  final VoidCallback onAddPressed;

  const RecipesScreen({
    super.key,
    this.onOpenDrawer,
    required this.onAddPressed,
  });

  @override
  State<RecipesScreen> createState() => _RecipesScreenState();

  /// Модальное окно расширенных фильтров (доступно с главного экрана и из Drawer)
  static Future<void> showAdvancedFiltersSheet(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => const _AdvancedFiltersSheet(),
    );
  }
}

class _RecipesScreenState extends State<RecipesScreen> {
  late final TextEditingController _searchCtrl;
  Timer? _searchDebounce;

  @override
  void initState() {
    super.initState();
    _searchCtrl = TextEditingController();
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _onSearchChanged(AppProvider provider, String value) {
    _searchDebounce?.cancel();
    if (value.isEmpty) {
      provider.setSearchQuery('');
      return;
    }
    _searchDebounce = Timer(const Duration(milliseconds: 140), () {
      if (mounted) {
        provider.setSearchQuery(value);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final s = AppStrings.forCode(provider.settings.localeCode);
    final cs = Theme.of(context).colorScheme;
    final sem = ChefSemanticColors.of(context);
    final filtered = provider.filteredRecipes;

    // Only sync controller if query was cleared externally (e.g. Reset filters)
    if (provider.searchQuery.isEmpty &&
        _searchCtrl.text.isNotEmpty &&
        !(_searchDebounce?.isActive ?? false)) {
      _searchCtrl.clear();
    }

    final selectedCat = provider.selectedCategoryId == null
        ? null
        : provider.categories
            .where((c) => c.id == provider.selectedCategoryId)
            .firstOrNull;
    final selectedCatName = selectedCat == null
        ? s.allCategory
        : s.categoryName(selectedCat.id, selectedCat.name);

    return Scaffold(
      appBar: AppBar(
        leading: widget.onOpenDrawer != null
            ? IconButton(
                tooltip: s.menuTooltip,
                icon: const Icon(Icons.menu_rounded),
                onPressed: widget.onOpenDrawer,
              )
            : null,
        titleSpacing: 0,
        title: InkWell(
          onTap: () => _showCategoryPickerSheet(context, provider),
          borderRadius: BorderRadius.circular(ChefTokens.radiusSm),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        selectedCatName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 22,
                      color: cs.onSurfaceVariant,
                    ),
                  ],
                ),
                Text(
                  ChefFormatters.recipesCount(
                    filtered.length,
                    localeCode: s.localeCode,
                  ),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ),
        actions: [
          IconButton(
            tooltip: switch (provider.recipeViewMode) {
              RecipeViewMode.grid => s.listViewTooltip,
              RecipeViewMode.list => s.compactViewTooltip,
              RecipeViewMode.compact => s.gridViewTooltip,
            },
            icon: Icon(
              switch (provider.recipeViewMode) {
                RecipeViewMode.grid => Icons.view_list_rounded,
                RecipeViewMode.list => Icons.view_headline_rounded,
                RecipeViewMode.compact => Icons.grid_view_rounded,
              },
            ),
            onPressed: provider.cycleRecipeViewMode,
          ),
          IconButton(
            tooltip: s.viewHistory,
            icon: const Icon(Icons.history_rounded),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const HistoryScreen()),
              );
            },
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final crossAxisCount = width >= 960 ? 4 : (width >= 600 ? 3 : 2);

          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1200),
              child: CustomScrollView(
                scrollCacheExtent: const ScrollCacheExtent.pixels(600),
                slivers: [
                  // Строка поиска + 3 быстрые кнопки
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                      child: Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _searchCtrl,
                              onChanged: (v) => _onSearchChanged(provider, v),
                              decoration: InputDecoration(
                                hintText: s.searchRecipesHint,
                                prefixIcon:
                                    const Icon(Icons.search_rounded, size: 20),
                                suffixIcon: (_searchCtrl.text.isNotEmpty ||
                                        provider.searchQuery.isNotEmpty)
                                    ? IconButton(
                                        icon: const Icon(Icons.close_rounded,
                                            size: 18),
                                        onPressed: () {
                                          _searchDebounce?.cancel();
                                          _searchCtrl.clear();
                                          provider.setSearchQuery('');
                                        },
                                      )
                                    : null,
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 10,
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(
                                      ChefTokens.radiusPill),
                                  borderSide:
                                      BorderSide(color: cs.outlineVariant),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(
                                      ChefTokens.radiusPill),
                                  borderSide:
                                      BorderSide(color: cs.outlineVariant),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(
                                      ChefTokens.radiusPill),
                                  borderSide:
                                      BorderSide(color: cs.primary, width: 1.5),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Stack(
                            children: [
                              IconButton(
                                tooltip: s.advancedFilters,
                                icon: Icon(
                                  Icons.tune_rounded,
                                  color: provider.hasActiveAdvancedFilters
                                      ? cs.primary
                                      : cs.onSurfaceVariant,
                                ),
                                onPressed: () =>
                                    RecipesScreen.showAdvancedFiltersSheet(
                                        context),
                              ),
                              if (provider.hasActiveAdvancedFilters)
                                Positioned(
                                  top: 10,
                                  right: 10,
                                  child: Container(
                                    width: 8,
                                    height: 8,
                                    decoration: BoxDecoration(
                                      color: cs.primary,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          IconButton(
                            tooltip: s.sortTooltip,
                            icon: Icon(
                              Icons.swap_vert_rounded,
                              color: provider.sortMode != RecipeSortMode.newest
                                  ? cs.primary
                                  : cs.onSurfaceVariant,
                            ),
                            onPressed: () => _showSortSheet(context, provider),
                          ),
                          IconButton(
                            tooltip: s.onlyFavoritesTooltip,
                            icon: Icon(
                              provider.onlyFavorites
                                  ? Icons.favorite_rounded
                                  : Icons.favorite_border_rounded,
                              color: provider.onlyFavorites
                                  ? sem.favorite
                                  : cs.onSurfaceVariant,
                            ),
                            onPressed: provider.toggleOnlyFavorites,
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Быстрые чипы категорий
                  SliverToBoxAdapter(
                    child: SizedBox(
                      height: 44,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              label: Text(
                                '${s.allCategory} (${provider.recipes.length})',
                              ),
                              selected: provider.selectedCategoryId == null,
                              onSelected: (_) => provider.selectCategory(null),
                            ),
                          ),
                          for (final cat in provider.categories)
                            Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: ChoiceChip(
                                avatar: Icon(
                                  ChefIconMapper.fromName(cat.iconName),
                                  size: 16,
                                  color: provider.selectedCategoryId == cat.id
                                      ? cs.onPrimaryContainer
                                      : Color(cat.colorValue),
                                ),
                                label: Text(s.categoryName(cat.id, cat.name)),
                                selected: provider.selectedCategoryId == cat.id,
                                onSelected: (_) => provider.selectCategory(
                                  provider.selectedCategoryId == cat.id
                                      ? null
                                      : cat.id,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),

                  // Полоса сброса активных фильтров
                  if (provider.hasActiveAdvancedFilters ||
                      provider.onlyFavorites ||
                      provider.searchQuery.isNotEmpty)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                        child: Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            if (provider.onlyPreps)
                              Chip(
                                label: Text(s.onlyPrepsChip),
                                onDeleted: () => provider.applyAdvancedFilters(
                                  onlyPreps: false,
                                ),
                              ),
                            if (provider.maxTimeMinutes != null)
                              Chip(
                                label: Text(
                                    s.upToMinutes(provider.maxTimeMinutes!)),
                                onDeleted: () => provider.applyAdvancedFilters(
                                  clearMaxTime: true,
                                ),
                              ),
                            if (provider.maxCaloriesPerServing != null)
                              Chip(
                                label: Text(
                                  s.upToKcal(provider.maxCaloriesPerServing!),
                                ),
                                onDeleted: () => provider.applyAdvancedFilters(
                                  clearMaxCalories: true,
                                ),
                              ),
                            if (provider.ingredientFilter.isNotEmpty)
                              Chip(
                                label: Text(
                                    s.ingredientChip(provider.ingredientFilter)),
                                onDeleted: () => provider.applyAdvancedFilters(
                                  ingredientFilter: '',
                                ),
                              ),
                            TextButton.icon(
                              onPressed: () {
                                _searchDebounce?.cancel();
                                _searchCtrl.clear();
                                provider.resetAllFilters();
                              },
                              icon: const Icon(Icons.refresh_rounded, size: 16),
                              label: Text(s.reset),
                            ),
                          ],
                        ),
                      ),
                    ),

                  // Пустое состояние или сетка/список
                  if (filtered.isEmpty)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: _EmptyRecipesView(
                        hasFilters: provider.searchQuery.isNotEmpty ||
                            provider.selectedCategoryId != null ||
                            provider.onlyFavorites ||
                            provider.hasActiveAdvancedFilters,
                        onReset: () {
                          _searchDebounce?.cancel();
                          _searchCtrl.clear();
                          provider.resetAllFilters();
                        },
                        onAdd: widget.onAddPressed,
                      ),
                    )
                  else if (provider.recipeViewMode == RecipeViewMode.grid)
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 120),
                      sliver: SliverGrid(
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: crossAxisCount,
                          crossAxisSpacing: 12,
                          mainAxisSpacing: 16,
                          childAspectRatio: 0.72,
                        ),
                        delegate: SliverChildBuilderDelegate(
                          (context, idx) {
                            final recipe = filtered[idx];
                            return RecipeGridCard(
                              recipe: recipe,
                              categorySubtitle: provider.categoryNamesFor(
                                recipe,
                                localeCode: s.localeCode,
                              ),
                              nutrition: provider.getRecipeNutrition(recipe),
                              onTap: () => _openRecipe(context, recipe),
                              onToggleFavorite: () =>
                                  provider.toggleFavorite(recipe.id),
                            );
                          },
                          childCount: filtered.length,
                        ),
                      ),
                    )
                  else if (provider.recipeViewMode == RecipeViewMode.list)
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 120),
                      sliver: SliverList.separated(
                        itemCount: filtered.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (context, idx) {
                          final recipe = filtered[idx];
                          return RecipeListCard(
                            recipe: recipe,
                            categorySubtitle: provider.categoryNamesFor(
                              recipe,
                              localeCode: s.localeCode,
                            ),
                            nutrition: provider.getRecipeNutrition(recipe),
                            onTap: () => _openRecipe(context, recipe),
                            onToggleFavorite: () =>
                                provider.toggleFavorite(recipe.id),
                          );
                        },
                      ),
                    )
                  else
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 120),
                      sliver: SliverList.separated(
                        itemCount: filtered.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 6),
                        itemBuilder: (context, idx) {
                          final recipe = filtered[idx];
                          return RecipeCompactTile(
                            recipe: recipe,
                            categorySubtitle: provider.categoryNamesFor(
                              recipe,
                              localeCode: s.localeCode,
                            ),
                            nutrition: provider.getRecipeNutrition(recipe),
                            onTap: () => _openRecipe(context, recipe),
                            onToggleFavorite: () =>
                                provider.toggleFavorite(recipe.id),
                          );
                        },
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _openRecipe(BuildContext context, Recipe recipe) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => RecipeDetailScreen(recipeId: recipe.id),
      ),
    );
  }

  Future<void> _showCategoryPickerSheet(
    BuildContext context,
    AppProvider provider,
  ) {
    final s = AppStrings.read(context);
    return showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) {
        final cs = Theme.of(ctx).colorScheme;
        return SafeArea(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
            children: [
              Text(
                s.chooseCategory,
                style: Theme.of(ctx).textTheme.titleLarge,
              ),
              const SizedBox(height: 10),
              ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(ChefTokens.radiusSm),
                ),
                selected: provider.selectedCategoryId == null,
                selectedTileColor: cs.primaryContainer,
                leading: const Icon(Icons.menu_book_rounded),
                title: Text(s.allRecipes),
                trailing: Text(
                  ChefFormatters.recipesCount(
                    provider.recipes.length,
                    localeCode: s.localeCode,
                  ),
                  style: Theme.of(ctx).textTheme.bodySmall,
                ),
                onTap: () {
                  provider.selectCategory(null);
                  Navigator.pop(ctx);
                },
              ),
              const Divider(height: 12),
              for (final cat in provider.categories)
                ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(ChefTokens.radiusSm),
                  ),
                  selected: provider.selectedCategoryId == cat.id,
                  selectedTileColor: cs.primaryContainer,
                  leading: Icon(
                    ChefIconMapper.fromName(cat.iconName),
                    color: Color(cat.colorValue),
                  ),
                  title: Text(s.categoryName(cat.id, cat.name)),
                  trailing: Text(
                    '${provider.countRecipesInCategory(cat.id)}',
                    style: Theme.of(ctx).textTheme.labelMedium,
                  ),
                  onTap: () {
                    provider.selectCategory(cat.id);
                    Navigator.pop(ctx);
                  },
                ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _showSortSheet(BuildContext context, AppProvider provider) {
    final s = AppStrings.read(context);
    return showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) {
        final cs = Theme.of(ctx).colorScheme;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s.sortTitle, style: Theme.of(ctx).textTheme.titleLarge),
                const SizedBox(height: 10),
                for (final mode in RecipeSortMode.values)
                  ListTile(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(ChefTokens.radiusSm),
                    ),
                    selected: provider.sortMode == mode,
                    selectedTileColor: cs.primaryContainer,
                    leading: Icon(
                      provider.sortMode == mode
                          ? Icons.radio_button_checked_rounded
                          : Icons.radio_button_off_rounded,
                      color: provider.sortMode == mode
                          ? cs.primary
                          : cs.onSurfaceVariant,
                    ),
                    title: Text(s.sortModeLabel(mode)),
                    onTap: () {
                      provider.setSortMode(mode);
                      Navigator.pop(ctx);
                    },
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _AdvancedFiltersSheet extends StatefulWidget {
  const _AdvancedFiltersSheet();

  @override
  State<_AdvancedFiltersSheet> createState() => _AdvancedFiltersSheetState();
}

class _AdvancedFiltersSheetState extends State<_AdvancedFiltersSheet> {
  late Set<String> _tags;
  late bool _onlyPreps;
  int? _maxTime;
  int? _maxKcal;
  late TextEditingController _ingCtrl;

  @override
  void initState() {
    super.initState();
    final p = context.read<AppProvider>();
    _tags = Set<String>.from(p.selectedTagIds);
    _onlyPreps = p.onlyPreps;
    _maxTime = p.maxTimeMinutes;
    _maxKcal = p.maxCaloriesPerServing;
    _ingCtrl = TextEditingController(text: p.ingredientFilter);
  }

  @override
  void dispose() {
    _ingCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final s = AppStrings.forCode(provider.settings.localeCode);

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          0,
          16,
          MediaQuery.of(context).viewInsets.bottom + 20,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    s.advancedFilters,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: () {
                      provider.resetAllFilters();
                      Navigator.pop(context);
                    },
                    child: Text(s.resetAll),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(s.onlyPrepsTitle),
                subtitle: Text(s.onlyPrepsSubtitle),
                value: _onlyPreps,
                onChanged: (v) => setState(() => _onlyPreps = v),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _ingCtrl,
                decoration: InputDecoration(
                  labelText: s.containsIngredient,
                  hintText: s.containsIngredientHint,
                  prefixIcon: const Icon(Icons.kitchen_rounded),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                s.maxCookTime,
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final m in const [15, 30, 45, 60, 90])
                    ChoiceChip(
                      label: Text(s.upToMinutes(m)),
                      selected: _maxTime == m,
                      onSelected: (sel) =>
                          setState(() => _maxTime = sel ? m : null),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                s.maxCaloriesPerServing,
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final k in const [250, 400, 550, 700])
                    ChoiceChip(
                      label: Text(s.upToKcal(k)),
                      selected: _maxKcal == k,
                      onSelected: (sel) =>
                          setState(() => _maxKcal = sel ? k : null),
                    ),
                ],
              ),
              if (provider.tags.isNotEmpty) ...[
                const SizedBox(height: 16),
                Text(s.tagsLabel, style: Theme.of(context).textTheme.titleSmall),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final tag in provider.tags)
                      FilterChip(
                        label: Text('#${tag.name}'),
                        selected: _tags.contains(tag.id),
                        onSelected: (sel) {
                          setState(() {
                            if (sel) {
                              _tags.add(tag.id);
                            } else {
                              _tags.remove(tag.id);
                            }
                          });
                        },
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: FilledButton(
                  onPressed: () {
                    provider.applyAdvancedFilters(
                      tagIds: _tags,
                      onlyPreps: _onlyPreps,
                      maxTimeMinutes: _maxTime,
                      clearMaxTime: _maxTime == null,
                      maxCaloriesPerServing: _maxKcal,
                      clearMaxCalories: _maxKcal == null,
                      ingredientFilter: _ingCtrl.text.trim(),
                    );
                    Navigator.pop(context);
                  },
                  child: Text(s.applyFilters),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyRecipesView extends StatelessWidget {
  final bool hasFilters;
  final VoidCallback onReset;
  final VoidCallback onAdd;

  const _EmptyRecipesView({
    required this.hasFilters,
    required this.onReset,
    required this.onAdd,
  });

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final cs = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              hasFilters ? Icons.search_off_rounded : Icons.menu_book_rounded,
              size: 56,
              color: cs.outline,
            ),
            const SizedBox(height: 12),
            Text(
              hasFilters ? s.emptyFilteredTitle : s.emptyCatalogTitle,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 6),
            Text(
              hasFilters ? s.emptyFilteredSubtitle : s.emptyCatalogSubtitle,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: hasFilters ? onReset : onAdd,
              icon: Icon(
                hasFilters ? Icons.refresh_rounded : Icons.add_rounded,
              ),
              label: Text(hasFilters ? s.resetFilters : s.addRecipe),
            ),
          ],
        ),
      ),
    );
  }
}
