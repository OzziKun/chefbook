import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../l10n/app_strings.dart';
import '../models/app_settings.dart';
import '../models/recipe.dart';
import '../models/recipe_book.dart';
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
    final activeBook = provider.selectedBook;
    final isHomeOverview = activeBook == null;
    final displayed = isHomeOverview && !provider.hasActiveFilters
        ? provider.homeFeedRecipes
        : provider.filteredRecipes;

    // Only sync controller if query was cleared externally (e.g. Reset filters)
    if (provider.searchQuery.isEmpty &&
        _searchCtrl.text.isNotEmpty &&
        !(_searchDebounce?.isActive ?? false)) {
      _searchCtrl.clear();
    }

    final scopedCategories = provider.categoriesForBook(activeBook?.id);
    final scopedTags = provider.tagsForBook(activeBook?.id);

    final selectedCat = provider.selectedCategoryId == null
        ? null
        : provider.categories
            .where((c) => c.id == provider.selectedCategoryId)
            .firstOrNull;
    final selectedCatName = selectedCat == null
        ? s.allCategory
        : s.categoryName(selectedCat.id, selectedCat.name);

    final activeBookLabel = activeBook != null
        ? provider.bookDisplayName(activeBook, localeCode: s.localeCode)
        : null;

    return PopScope(
      canPop: isHomeOverview,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !isHomeOverview) {
          provider.selectBook(null);
        }
      },
      child: Scaffold(
        appBar: AppBar(
          leading: !isHomeOverview
              ? IconButton(
                  tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                  icon: const Icon(Icons.arrow_back_rounded),
                  onPressed: () => provider.selectBook(null),
                )
              : (widget.onOpenDrawer != null
                  ? IconButton(
                      tooltip: s.menuTooltip,
                      icon: const Icon(Icons.menu_rounded),
                      onPressed: widget.onOpenDrawer,
                    )
                  : null),
          titleSpacing: 0,
          title: isHomeOverview
              ? InkWell(
                  onTap: () => _showCategoryPickerSheet(context, provider),
                  borderRadius: BorderRadius.circular(ChefTokens.radiusSm),
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: Text(
                                selectedCat != null
                                    ? selectedCatName
                                    : s.appTitle,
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
                            displayed.length,
                            localeCode: s.localeCode,
                          ),
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                )
              : InkWell(
                  onTap: () => _showBookEditorSheet(
                    context,
                    provider,
                    existing: activeBook,
                  ),
                  borderRadius: BorderRadius.circular(ChefTokens.radiusSm),
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color: Color(activeBook.colorValue)
                                .withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                            ChefIconMapper.fromName(activeBook.iconName),
                            size: 18,
                            color: Color(activeBook.colorValue),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Flexible(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                activeBookLabel!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.titleLarge,
                              ),
                              Text(
                                ChefFormatters.recipesCount(
                                  displayed.length,
                                  localeCode: s.localeCode,
                                ),
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
          actions: [
            if (!isHomeOverview) ...[
              IconButton(
                tooltip: s.hideBookFromOverviewTitle,
                icon: Icon(
                  activeBook.hiddenFromOverview
                      ? Icons.visibility_off_rounded
                      : Icons.visibility_outlined,
                  color: activeBook.hiddenFromOverview
                      ? cs.primary
                      : cs.onSurfaceVariant,
                ),
                onPressed: () async {
                  final willHide = !activeBook.hiddenFromOverview;
                  await provider.toggleBookHiddenFromOverview(activeBook.id);
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).clearSnackBars();
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        willHide
                            ? s.bookHiddenSnack(activeBookLabel!)
                            : s.bookShownSnack(activeBookLabel!),
                      ),
                    ),
                  );
                },
              ),
              IconButton(
                tooltip: s.editBookTitle,
                icon: const Icon(Icons.edit_outlined),
                onPressed: () => _showBookEditorSheet(
                  context,
                  provider,
                  existing: activeBook,
                ),
              ),
            ],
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
            if (isHomeOverview)
              IconButton(
                tooltip: s.viewHistory,
                icon: const Icon(Icons.history_rounded),
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                        builder: (_) => const HistoryScreen()),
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
                    // Строка поиска + быстрые фильтры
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
                                  hintText: activeBookLabel != null
                                      ? s.searchInBookHint(activeBookLabel)
                                      : s.searchRecipesHint,
                                  prefixIcon: const Icon(Icons.search_rounded,
                                      size: 20),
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
                                    borderSide: BorderSide(
                                        color: cs.primary, width: 1.5),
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
                              onPressed: () =>
                                  _showSortSheet(context, provider),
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

                    // Опция «Искать в скрытых книгах», когда пользователь ищет на главном экране
                    if (isHomeOverview &&
                        provider.hasHiddenBooks &&
                        provider.searchQuery.isNotEmpty)
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: FilterChip(
                              avatar: Icon(
                                provider.includeHiddenBooksInSearch
                                    ? Icons.visibility_rounded
                                    : Icons.visibility_off_outlined,
                                size: 16,
                              ),
                              label: Text(s.includeHiddenBooksChip),
                              selected: provider.includeHiddenBooksInSearch,
                              onSelected: (_) =>
                                  provider.toggleIncludeHiddenBooksInSearch(),
                            ),
                          ),
                        ),
                      ),

                    // Полка иконок Книг / Кухонь на главном экране
                    if (isHomeOverview && provider.searchQuery.isEmpty)
                      SliverToBoxAdapter(
                        child: _BooksShelfSection(
                          books: provider.books,
                          provider: provider,
                          s: s,
                          onOpenBook: (book) => provider.selectBook(book.id),
                          onEditBook: (book) => _showBookEditorSheet(
                            context,
                            provider,
                            existing: book,
                          ),
                          onCreateBook: () =>
                              _showBookEditorSheet(context, provider),
                        ),
                      ),

                    // Переключатель главного экрана: Избранное / Все активные / Недавние
                    if (isHomeOverview && !provider.hasActiveFilters)
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: [
                                ChoiceChip(
                                  avatar: Icon(
                                    Icons.favorite_rounded,
                                    size: 16,
                                    color: provider.settings.homeFeedMode ==
                                            HomeFeedMode.favorites
                                        ? cs.onPrimaryContainer
                                        : sem.favorite,
                                  ),
                                  label: Text(s.homeFeedFavorites),
                                  selected: provider.settings.homeFeedMode ==
                                      HomeFeedMode.favorites,
                                  onSelected: (_) => provider
                                      .setHomeFeedMode(HomeFeedMode.favorites),
                                ),
                                const SizedBox(width: 8),
                                ChoiceChip(
                                  label: Text(s.homeFeedAllActive),
                                  selected: provider.settings.homeFeedMode ==
                                      HomeFeedMode.allActive,
                                  onSelected: (_) => provider
                                      .setHomeFeedMode(HomeFeedMode.allActive),
                                ),
                                const SizedBox(width: 8),
                                ChoiceChip(
                                  label: Text(s.homeFeedRecent),
                                  selected: provider.settings.homeFeedMode ==
                                      HomeFeedMode.recent,
                                  onSelected: (_) => provider
                                      .setHomeFeedMode(HomeFeedMode.recent),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),

                    // Внутри книги (или в режиме «Все активные»): чипы разделов и категорий
                    if (!isHomeOverview ||
                        provider.settings.homeFeedMode ==
                            HomeFeedMode.allActive ||
                        provider.selectedCategoryId != null)
                      SliverToBoxAdapter(
                        child: SizedBox(
                          height: 46,
                          child: ListView(
                            scrollDirection: Axis.horizontal,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 2,
                            ),
                            children: [
                              Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: ChoiceChip(
                                  label: Text(
                                    '${s.allCategory} (${provider.countRecipesInCategory(null)})',
                                  ),
                                  selected:
                                      provider.selectedCategoryId == null &&
                                          provider.selectedTagIds.isEmpty,
                                  onSelected: (_) {
                                    provider.selectCategory(null);
                                    if (provider.selectedTagIds.isNotEmpty) {
                                      provider.applyAdvancedFilters(
                                        tagIds: const {},
                                      );
                                    }
                                  },
                                ),
                              ),
                              for (final cat in scopedCategories)
                                if (!(activeBook != null &&
                                    activeBook.id == RecipeBook.fujiId &&
                                    cat.id == 'cat_fuji'))
                                  Padding(
                                    padding: const EdgeInsets.only(right: 8),
                                    child: ChoiceChip(
                                      avatar: Icon(
                                        ChefIconMapper.fromName(cat.iconName),
                                        size: 16,
                                        color: provider.selectedCategoryId ==
                                                cat.id
                                            ? cs.onPrimaryContainer
                                            : Color(cat.colorValue),
                                      ),
                                      label: Text(
                                          s.categoryName(cat.id, cat.name)),
                                      selected:
                                          provider.selectedCategoryId == cat.id,
                                      onSelected: (_) =>
                                          provider.selectCategory(
                                        provider.selectedCategoryId == cat.id
                                            ? null
                                            : cat.id,
                                      ),
                                    ),
                                  ),
                              if (!isHomeOverview)
                                for (final tag in scopedTags)
                                  Padding(
                                    padding: const EdgeInsets.only(right: 8),
                                    child: FilterChip(
                                      avatar: Container(
                                        width: 9,
                                        height: 9,
                                        decoration: BoxDecoration(
                                          color: Color(tag.colorValue),
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                      label: Text(tag.name),
                                      selected: provider.selectedTagIds
                                          .contains(tag.id),
                                      onSelected: (sel) {
                                        final next = Set<String>.from(
                                          provider.selectedTagIds,
                                        );
                                        if (sel) {
                                          next.add(tag.id);
                                        } else {
                                          next.remove(tag.id);
                                        }
                                        provider.applyAdvancedFilters(
                                          tagIds: next,
                                        );
                                      },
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
                                  onDeleted: () =>
                                      provider.applyAdvancedFilters(
                                    onlyPreps: false,
                                  ),
                                ),
                              if (provider.maxTimeMinutes != null)
                                Chip(
                                  label: Text(
                                      s.upToMinutes(provider.maxTimeMinutes!)),
                                  onDeleted: () =>
                                      provider.applyAdvancedFilters(
                                    clearMaxTime: true,
                                  ),
                                ),
                              if (provider.maxCaloriesPerServing != null)
                                Chip(
                                  label: Text(
                                    s.upToKcal(provider.maxCaloriesPerServing!),
                                  ),
                                  onDeleted: () =>
                                      provider.applyAdvancedFilters(
                                    clearMaxCalories: true,
                                  ),
                                ),
                              if (provider.ingredientFilter.isNotEmpty)
                                Chip(
                                  label: Text(s
                                      .ingredientChip(provider.ingredientFilter)),
                                  onDeleted: () =>
                                      provider.applyAdvancedFilters(
                                    ingredientFilter: '',
                                  ),
                                ),
                              TextButton.icon(
                                onPressed: () {
                                  _searchDebounce?.cancel();
                                  _searchCtrl.clear();
                                  provider.resetAllFilters();
                                },
                                icon:
                                    const Icon(Icons.refresh_rounded, size: 16),
                                label: Text(s.reset),
                              ),
                            ],
                          ),
                        ),
                      ),

                    // Пустое состояние или сетка/список
                    if (displayed.isEmpty)
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: isHomeOverview &&
                                !provider.hasActiveFilters &&
                                provider.settings.homeFeedMode ==
                                    HomeFeedMode.favorites
                            ? _EmptyHomeFavoritesView(
                                onShowAll: () => provider
                                    .setHomeFeedMode(HomeFeedMode.allActive),
                              )
                            : _EmptyRecipesView(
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
                        padding: const EdgeInsets.fromLTRB(16, 10, 16, 120),
                        sliver: SliverGrid(
                          gridDelegate:
                              SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: crossAxisCount,
                            crossAxisSpacing: 12,
                            mainAxisSpacing: 16,
                            childAspectRatio: 0.72,
                          ),
                          delegate: SliverChildBuilderDelegate(
                            (context, idx) {
                              final recipe = displayed[idx];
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
                            childCount: displayed.length,
                          ),
                        ),
                      )
                    else if (provider.recipeViewMode == RecipeViewMode.list)
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(16, 10, 16, 120),
                        sliver: SliverList.separated(
                          itemCount: displayed.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 10),
                          itemBuilder: (context, idx) {
                            final recipe = displayed[idx];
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
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
                        sliver: SliverList.separated(
                          itemCount: displayed.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 6),
                          itemBuilder: (context, idx) {
                            final recipe = displayed[idx];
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

  Future<void> _showBookEditorSheet(
    BuildContext context,
    AppProvider provider, {
    RecipeBook? existing,
  }) async {
    final s = AppStrings.read(context);
    final nameCtrl = TextEditingController(
      text: existing != null
          ? provider.bookDisplayName(existing, localeCode: s.localeCode)
          : '',
    );
    var selectedIcon = existing?.iconName ?? 'restaurant';
    var selectedColor = existing?.colorValue ?? 0xFFF06A3E;
    var hidden = existing?.hiddenFromOverview ?? false;

    const iconChoices = [
      'home',
      'restaurant',
      'ramen_dining',
      'storefront',
      'bakery_dining',
      'cake',
      'local_fire_department',
      'local_bar',
      'room_service',
      'menu_book',
      'eco',
      'kitchen',
    ];
    const colorChoices = [
      0xFFF06A3E,
      0xFFE11D48,
      0xFF0EA5E9,
      0xFF10B981,
      0xFFF59E0B,
      0xFF8B5CF6,
      0xFF06B6D4,
      0xFF64748B,
    ];

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final cs = Theme.of(ctx).colorScheme;
          return SafeArea(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                16,
                0,
                16,
                MediaQuery.of(ctx).viewInsets.bottom + 20,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      existing == null ? s.createBookTitle : s.editBookTitle,
                      style: Theme.of(ctx).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: nameCtrl,
                      autofocus: existing == null,
                      decoration: InputDecoration(
                        labelText: s.bookNameLabel,
                        prefixIcon: Icon(
                          ChefIconMapper.fromName(selectedIcon),
                          color: Color(selectedColor),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      s.bookIconLabel,
                      style: Theme.of(ctx).textTheme.labelLarge,
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final iconKey in iconChoices)
                          InkWell(
                            onTap: () =>
                                setSheetState(() => selectedIcon = iconKey),
                            borderRadius: BorderRadius.circular(12),
                            child: Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: selectedIcon == iconKey
                                    ? Color(selectedColor)
                                        .withValues(alpha: 0.18)
                                    : cs.surfaceContainerHigh,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: selectedIcon == iconKey
                                      ? Color(selectedColor)
                                      : cs.outlineVariant,
                                  width: selectedIcon == iconKey ? 1.8 : 1,
                                ),
                              ),
                              child: Icon(
                                ChefIconMapper.fromName(iconKey),
                                size: 22,
                                color: selectedIcon == iconKey
                                    ? Color(selectedColor)
                                    : cs.onSurfaceVariant,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text(
                      s.bookColorLabel,
                      style: Theme.of(ctx).textTheme.labelLarge,
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 10,
                      runSpacing: 8,
                      children: [
                        for (final col in colorChoices)
                          GestureDetector(
                            onTap: () =>
                                setSheetState(() => selectedColor = col),
                            child: Container(
                              width: 32,
                              height: 32,
                              decoration: BoxDecoration(
                                color: Color(col),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: selectedColor == col
                                      ? cs.onSurface
                                      : Colors.transparent,
                                  width: 2.5,
                                ),
                              ),
                              child: selectedColor == col
                                  ? const Icon(Icons.check_rounded,
                                      size: 16, color: Colors.white)
                                  : null,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(s.hideBookFromOverviewTitle),
                      subtitle: Text(s.hideBookFromOverviewSubtitle),
                      value: hidden,
                      onChanged: (v) => setSheetState(() => hidden = v),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        if (existing != null && !existing.isSystem)
                          TextButton.icon(
                            onPressed: () async {
                              final cnt =
                                  provider.countRecipesInBook(existing.id);
                              final ok = await showDialog<bool>(
                                context: ctx,
                                builder: (dCtx) => AlertDialog(
                                  title: Text(s.deleteBookBtn),
                                  content: Text(
                                    s.deleteBookConfirm(existing.name, cnt),
                                  ),
                                  actions: [
                                    TextButton(
                                      onPressed: () =>
                                          Navigator.pop(dCtx, false),
                                      child: Text(s.cancel),
                                    ),
                                    FilledButton(
                                      onPressed: () =>
                                          Navigator.pop(dCtx, true),
                                      child: Text(s.delete),
                                    ),
                                  ],
                                ),
                              );
                              if (ok == true) {
                                await provider.deleteBook(existing.id);
                                if (ctx.mounted) Navigator.pop(ctx);
                              }
                            },
                            icon: Icon(Icons.delete_outline_rounded,
                                color: cs.error),
                            label: Text(
                              s.deleteBookBtn,
                              style: TextStyle(color: cs.error),
                            ),
                          ),
                        const Spacer(),
                        TextButton(
                          onPressed: () => Navigator.pop(ctx),
                          child: Text(s.cancel),
                        ),
                        const SizedBox(width: 8),
                        FilledButton(
                          onPressed: () async {
                            final title = nameCtrl.text.trim();
                            if (title.isEmpty) return;
                            final now = DateTime.now().toUtc();
                            final book = existing != null
                                ? existing.copyWith(
                                    name: title,
                                    iconName: selectedIcon,
                                    colorValue: selectedColor,
                                    hiddenFromOverview: hidden,
                                    updatedAt: now,
                                  )
                                : RecipeBook(
                                    id: 'book_${const Uuid().v4().substring(0, 8)}',
                                    name: title,
                                    iconName: selectedIcon,
                                    colorValue: selectedColor,
                                    hiddenFromOverview: hidden,
                                    sortOrder: provider.books.length,
                                    createdAt: now,
                                    updatedAt: now,
                                  );
                            await provider.saveBook(book);
                            if (ctx.mounted) Navigator.pop(ctx);
                          },
                          child: Text(s.save),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
    nameCtrl.dispose();
  }

  Future<void> _showCategoryPickerSheet(
    BuildContext context,
    AppProvider provider,
  ) {
    final s = AppStrings.read(context);
    final scopedCats = provider.categoriesForBook(provider.selectedBookId);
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
                    provider.countRecipesInCategory(null),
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
              for (final cat in scopedCats)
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

/// Горизонтальная полка иконок Книг / Ресторанов («Дом», «Fuji», «+ Новая книга»)
class _BooksShelfSection extends StatelessWidget {
  final List<RecipeBook> books;
  final AppProvider provider;
  final AppStrings s;
  final ValueChanged<RecipeBook> onOpenBook;
  final ValueChanged<RecipeBook> onEditBook;
  final VoidCallback onCreateBook;

  const _BooksShelfSection({
    required this.books,
    required this.provider,
    required this.s,
    required this.onOpenBook,
    required this.onEditBook,
    required this.onCreateBook,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: Text(
            s.booksSectionTitle,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: cs.onSurfaceVariant,
                ),
          ),
        ),
        SizedBox(
          height: 108,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              for (final book in books)
                Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: _BookIconTile(
                    book: book,
                    label: provider.bookDisplayName(
                      book,
                      localeCode: s.localeCode,
                    ),
                    count: provider.countRecipesInBook(book.id),
                    s: s,
                    onTap: () => onOpenBook(book),
                    onLongPress: () => onEditBook(book),
                  ),
                ),
              _AddBookTile(
                label: s.newBookTileLabel,
                onTap: onCreateBook,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _BookIconTile extends StatelessWidget {
  final RecipeBook book;
  final String label;
  final int count;
  final AppStrings s;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  const _BookIconTile({
    required this.book,
    required this.label,
    required this.count,
    required this.s,
    required this.onTap,
    required this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final accent = Color(book.colorValue);
    return Material(
      color: cs.surfaceContainerLow,
      borderRadius: BorderRadius.circular(ChefTokens.radiusCard),
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        borderRadius: BorderRadius.circular(ChefTokens.radiusCard),
        child: Container(
          width: 112,
          padding: const EdgeInsets.fromLTRB(10, 10, 10, 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(ChefTokens.radiusCard),
            border: Border.all(
              color: book.hiddenFromOverview
                  ? cs.outlineVariant.withValues(alpha: 0.7)
                  : accent.withValues(alpha: 0.35),
            ),
          ),
          child: Stack(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      ChefIconMapper.fromName(book.iconName),
                      color: accent,
                      size: 22,
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                      Text(
                        ChefFormatters.recipesCount(
                          count,
                          localeCode: s.localeCode,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              fontSize: 11,
                              color: cs.onSurfaceVariant,
                            ),
                      ),
                    ],
                  ),
                ],
              ),
              if (book.hiddenFromOverview)
                Positioned(
                  top: 0,
                  right: 0,
                  child: Tooltip(
                    message: s.bookHiddenBadge,
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: cs.surfaceContainerHighest,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.visibility_off_rounded,
                        size: 13,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AddBookTile extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const _AddBookTile({
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Material(
      color: cs.surfaceContainerLow.withValues(alpha: 0.6),
      borderRadius: BorderRadius.circular(ChefTokens.radiusCard),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(ChefTokens.radiusCard),
        child: Container(
          width: 100,
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(ChefTokens.radiusCard),
            border: Border.all(
              color: cs.outlineVariant,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.add_rounded, size: 26, color: cs.primary),
              const SizedBox(height: 6),
              Text(
                label,
                maxLines: 2,
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: cs.primary,
                      fontWeight: FontWeight.w600,
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyHomeFavoritesView extends StatelessWidget {
  final VoidCallback onShowAll;

  const _EmptyHomeFavoritesView({required this.onShowAll});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final s = AppStrings.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.favorite_border_rounded,
              size: 46,
              color: cs.onSurfaceVariant,
            ),
            const SizedBox(height: 10),
            Text(
              s.emptyFavoritesHomeTitle,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 6),
            Text(
              s.emptyFavoritesHomeSubtitle,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 14),
            OutlinedButton.icon(
              onPressed: onShowAll,
              icon: const Icon(Icons.menu_book_rounded, size: 18),
              label: Text(s.showAllActiveBtn),
            ),
          ],
        ),
      ),
    );
  }
}
