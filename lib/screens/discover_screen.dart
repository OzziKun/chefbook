import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/curated_search_catalog.dart';
import '../l10n/app_strings.dart';
import '../models/recipe.dart';
import '../providers/app_provider.dart';
import '../theme/chef_theme.dart';
import '../utils/formatters.dart';
import '../widgets/recipe_cover.dart';
import 'import_search_screen.dart';
import 'recipe_detail_screen.dart';

/// Вкладка 2: «Обзор / Discover» — отборные коллекции шефа (18+ техкарт), живой онлайн-поиск и 1-тап сохранение в книгу
class DiscoverScreen extends StatefulWidget {
  final VoidCallback? onOpenDrawer;

  const DiscoverScreen({super.key, this.onOpenDrawer});

  @override
  State<DiscoverScreen> createState() => _DiscoverScreenState();
}

class _DiscoverScreenState extends State<DiscoverScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  Timer? _searchDebounce;

  String _selectedCollectionId = 'all';
  String _query = '';
  bool _isSearchingOnline = false;
  List<RecipeSearchResult> _onlineResults = const [];
  String? _savingId;

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _onSearchChanged(String val) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 180), () {
      if (!mounted) return;
      setState(() {
        _query = val.trim();
        if (_query.isEmpty) {
          _onlineResults = const [];
        }
      });
    });
  }

  Future<void> _searchOnline(AppProvider provider) async {
    final q = _searchCtrl.text.trim();
    if (q.isEmpty) return;
    setState(() {
      _query = q;
      _isSearchingOnline = true;
    });
    final all = await provider.searchService.searchRecipes(q);
    if (!mounted) return;
    setState(() {
      _isSearchingOnline = false;
      _onlineResults =
          all.where((e) => e.sourceName == 'TheMealDB').toList();
    });
  }

  Future<void> _saveRecipeToBook(
    BuildContext context,
    AppProvider provider,
    RecipeSearchResult item,
    AppStrings s,
  ) async {
    final prebuilt = item.prebuiltRecipe;
    if (prebuilt == null) return;
    HapticFeedback.selectionClick();

    // Если рецепт уже сохранён — сразу откроем его
    final existing = provider.recipes.where((r) {
      if (r.id == prebuilt.id) return true;
      return r.title.trim().toLowerCase().replaceAll('ё', 'е') ==
          prebuilt.title.trim().toLowerCase().replaceAll('ё', 'е');
    }).firstOrNull;
    if (existing != null) {
      if (!context.mounted) return;
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => RecipeDetailScreen(recipeId: existing.id),
        ),
      );
      return;
    }

    setState(() => _savingId = item.id);
    Recipe toSave = prebuilt;
    if (item.sourceName == 'TheMealDB' &&
        provider.settings.autoTranslateImports &&
        provider.settings.hasAiKey) {
      final translated = await provider.aiService.translateRecipeToRussian(
        recipe: prebuilt,
        settings: provider.settings,
      );
      if (translated != null) {
        toSave = translated.copyWith(isImported: true);
      }
    }

    await provider.saveRecipe(toSave);
    if (!context.mounted) return;
    setState(() => _savingId = null);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(s.savedSnack(toSave.title)),
        action: SnackBarAction(
          label: s.open,
          onPressed: () {
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => RecipeDetailScreen(recipeId: toSave.id),
              ),
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final s = AppStrings.forCode(provider.settings.localeCode);
    final cs = Theme.of(context).colorScheme;
    final isWide = MediaQuery.sizeOf(context).width >= 720;

    final curated = CuratedSearchCatalog.searchLocalCurated(
      _query,
      collectionId: _selectedCollectionId,
    );

    return Scaffold(
      appBar: AppBar(
        leading: widget.onOpenDrawer != null
            ? IconButton(
                tooltip: s.menuTooltip,
                icon: const Icon(Icons.menu_rounded),
                onPressed: widget.onOpenDrawer,
              )
            : null,
        title: Text(s.discoverTitle),
        actions: [
          IconButton(
            tooltip: s.importUrlTooltip,
            icon: const Icon(Icons.link_rounded),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const ImportSearchScreen(initialTab: 0),
                ),
              );
            },
          ),
        ],
      ),
      body: CustomScrollView(
        slivers: [
          // Верхний поиск-пилюля + чипы коллекций
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _searchCtrl,
                          textInputAction: TextInputAction.search,
                          onChanged: _onSearchChanged,
                          onSubmitted: (_) => _searchOnline(provider),
                          decoration: InputDecoration(
                            hintText: s.discoverSearchHint,
                            prefixIcon: const Icon(Icons.search_rounded),
                            suffixIcon: _query.isNotEmpty
                                ? IconButton(
                                    tooltip: s.clear,
                                    icon: const Icon(Icons.close_rounded, size: 18),
                                    onPressed: () {
                                      _searchCtrl.clear();
                                      setState(() {
                                        _query = '';
                                        _onlineResults = const [];
                                      });
                                    },
                                  )
                                : null,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(
                                ChefTokens.radiusPill,
                              ),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(
                                ChefTokens.radiusPill,
                              ),
                              borderSide: BorderSide(color: cs.outlineVariant),
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 12,
                            ),
                          ),
                        ),
                      ),
                      if (_query.isNotEmpty) ...[
                        const SizedBox(width: 8),
                        FilledButton.tonalIcon(
                          onPressed: _isSearchingOnline
                              ? null
                              : () => _searchOnline(provider),
                          icon: _isSearchingOnline
                              ? const SizedBox(
                                  width: 15,
                                  height: 15,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.public_rounded, size: 18),
                          label: Text(s.findBtn),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 12),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final col in CuratedSearchCatalog.collections)
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              label: Text(col.label(s.localeCode)),
                              selected: _selectedCollectionId == col.id,
                              onSelected: (_) {
                                HapticFeedback.selectionClick();
                                setState(() => _selectedCollectionId = col.id);
                              },
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Text(
                        '${s.curatedResultsHeader} (${curated.length})',
                        style: Theme.of(context).textTheme.labelMedium?.copyWith(
                              color: cs.primary,
                              letterSpacing: 0.6,
                            ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          // Курируемые карточки
          if (curated.isEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
                child: Column(
                  children: [
                    Icon(Icons.explore_outlined, size: 44, color: cs.outline),
                    const SizedBox(height: 10),
                    Text(
                      s.nothingFoundSearch,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: cs.onSurfaceVariant,
                          ),
                    ),
                    if (_query.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      FilledButton.tonalIcon(
                        onPressed: _isSearchingOnline
                            ? null
                            : () => _searchOnline(provider),
                        icon: const Icon(Icons.public_rounded, size: 18),
                        label: Text(s.searchOnlinePrompt),
                      ),
                    ],
                  ],
                ),
              ),
            )
          else if (isWide)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              sliver: SliverGrid(
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 520,
                  mainAxisExtent: 156,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 10,
                ),
                delegate: SliverChildBuilderDelegate(
                  (context, index) => _buildDiscoverCard(
                    context,
                    provider,
                    curated[index],
                    s,
                  ),
                  childCount: curated.length,
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, index) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _buildDiscoverCard(
                      context,
                      provider,
                      curated[index],
                      s,
                    ),
                  ),
                  childCount: curated.length,
                ),
              ),
            ),

          // Онлайн результаты (TheMealDB), если пользователь искал
          if (_onlineResults.isNotEmpty) ...[
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
                child: Text(
                  '${s.onlineResultsHeader} (${_onlineResults.length})',
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: cs.secondary,
                        letterSpacing: 0.6,
                      ),
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, index) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _buildDiscoverCard(
                      context,
                      provider,
                      _onlineResults[index],
                      s,
                    ),
                  ),
                  childCount: _onlineResults.length,
                ),
              ),
            ),
          ],

          // Тизер-карточка: Шефы и авторские сборники — скоро
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 100),
              child: Card(
                color: cs.surfaceContainer,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: cs.primaryContainer,
                          borderRadius:
                              BorderRadius.circular(ChefTokens.radiusSm),
                        ),
                        child: Icon(
                          Icons.auto_awesome_rounded,
                          color: cs.onPrimaryContainer,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              s.discoverComingSoonTitle,
                              style: Theme.of(context).textTheme.titleSmall,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              s.discoverComingSoonBody,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDiscoverCard(
    BuildContext context,
    AppProvider provider,
    RecipeSearchResult item,
    AppStrings s,
  ) {
    final cs = Theme.of(context).colorScheme;
    final recipe = item.prebuiltRecipe;
    final isSaved = recipe != null && provider.isRecipeAlreadySaved(recipe);
    final isSaving = _savingId == item.id;
    final mins = item.estimatedMinutes ?? recipe?.totalTimeMinutes ?? 0;

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 90,
              height: 98,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (recipe != null)
                    RecipeCover(
                      recipe: recipe,
                      iconSize: 30,
                      cacheWidth: 220,
                      borderRadius: BorderRadius.circular(ChefTokens.radiusSm),
                    )
                  else
                    Container(
                      decoration: BoxDecoration(
                        color: cs.surfaceContainerHigh,
                        borderRadius:
                            BorderRadius.circular(ChefTokens.radiusSm),
                      ),
                      child: const Icon(Icons.restaurant_rounded),
                    ),
                  if (recipe?.isPrep == true)
                    Positioned(
                      top: 4,
                      left: 4,
                      child: PrepBadge(overlayStyle: true, label: s.prepShort),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.localizedTitle(s.localeCode),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${item.localizedSubtitle(s.localeCode)}'
                    '${mins > 0 ? ' · ${ChefFormatters.formatDurationMinutes(mins, localeCode: s.localeCode)}' : ''}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      if (recipe != null)
                        Flexible(
                          child: Text(
                            ChefFormatters.ingredientsCount(
                              recipe.ingredients.length,
                              localeCode: s.localeCode,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context)
                                .textTheme
                                .labelSmall
                                ?.copyWith(
                                  color: cs.onSurfaceVariant,
                                ),
                          ),
                        ),
                      const SizedBox(width: 8),
                      Flexible(
                        flex: 2,
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: isSaved
                              ? FilledButton.tonalIcon(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: cs.secondaryContainer,
                                    foregroundColor: cs.onSecondaryContainer,
                                    visualDensity: VisualDensity.compact,
                                    tapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 4,
                                    ),
                                  ),
                                  onPressed: () => _saveRecipeToBook(
                                    context,
                                    provider,
                                    item,
                                    s,
                                  ),
                                  icon: const Icon(
                                    Icons.check_circle_rounded,
                                    size: 15,
                                  ),
                                  label: Text(
                                    s.savedInMyRecipes,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                )
                              : FilledButton.tonalIcon(
                                  style: FilledButton.styleFrom(
                                    visualDensity: VisualDensity.compact,
                                    tapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 4,
                                    ),
                                  ),
                                  onPressed: isSaving
                                      ? null
                                      : () => _saveRecipeToBook(
                                            context,
                                            provider,
                                            item,
                                            s,
                                          ),
                                  icon: isSaving
                                      ? const SizedBox(
                                          width: 14,
                                          height: 14,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                          ),
                                        )
                                      : const Icon(
                                          Icons.bookmark_add_outlined,
                                          size: 15,
                                        ),
                                  label: Text(
                                    s.saveToMyRecipes,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
