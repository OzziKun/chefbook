import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/curated_search_catalog.dart';
import '../l10n/app_strings.dart';
import '../providers/app_provider.dart';
import '../theme/chef_theme.dart';
import '../utils/formatters.dart';
import '../widgets/recipe_cover.dart';
import 'import_search_screen.dart';
import 'recipe_detail_screen.dart';
import 'recipe_preview_screen.dart';

/// Вкладка 2: «Обзор / Discover» — отборные коллекции шефа (18+ техкарт), живой онлайн-поиск и предпросмотр перед сохранением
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
  bool _hasSearchedOnline = false;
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
        _hasSearchedOnline = false;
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
      _hasSearchedOnline = false;
    });
    final all = await provider.searchService.searchRecipes(
      q,
      searchProxyUrl: provider.settings.searchProxyUrl,
    );
    if (!mounted) return;
    setState(() {
      _isSearchingOnline = false;
      _hasSearchedOnline = true;
      _onlineResults = all.where((e) => e.sourceName != 'ChefBook').toList();
    });
  }

  void _openPreview(BuildContext context, AppProvider provider, RecipeSearchResult item) {
    HapticFeedback.selectionClick();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => RecipePreviewScreen(
          item: item,
          translateToRussian: provider.settings.autoTranslateImports,
        ),
      ),
    );
  }

  Future<void> _saveRecipeToBook(
    BuildContext context,
    AppProvider provider,
    RecipeSearchResult item,
    AppStrings s,
  ) async {
    HapticFeedback.selectionClick();

    // Если рецепт уже сохранён — сразу откроем его
    final normTitle =
        item.title.trim().toLowerCase().replaceAll('ё', 'е');
    final prebuilt = item.prebuiltRecipe;
    final existing = provider.recipes.where((r) {
      if (prebuilt != null && r.id == prebuilt.id) return true;
      final rTitle = r.title.trim().toLowerCase().replaceAll('ё', 'е');
      if (prebuilt != null &&
          rTitle == prebuilt.title.trim().toLowerCase().replaceAll('ё', 'е')) {
        return true;
      }
      if (rTitle == normTitle) return true;
      if (item.sourceUrl != null &&
          item.sourceUrl!.isNotEmpty &&
          r.sourceUrl == item.sourceUrl) {
        return true;
      }
      return false;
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
    try {
      final resolved = await provider.searchService.resolveFullRecipe(
        item,
        settings: provider.settings,
        importer: provider.importerService,
        aiService: provider.aiService,
        translateToTargetLanguage: provider.settings.autoTranslateImports,
        targetLocale: provider.settings.localeCode,
      );
      if (!context.mounted) return;
      if (resolved.recipe == null) {
        setState(() => _savingId = null);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(resolved.error ?? s.previewLoadErrorTitle),
          ),
        );
        return;
      }

      final toSave = resolved.recipe!;
      await provider.saveRecipe(toSave);
      if (!context.mounted) return;
      setState(() => _savingId = null);

      ScaffoldMessenger.of(context).clearSnackBars();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          persist: false,
          duration: const Duration(seconds: 4),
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
    } catch (e) {
      if (!context.mounted) return;
      setState(() => _savingId = null);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${s.previewLoadErrorTitle}: $e')),
      );
    }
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

          // Онлайн результаты (1000.menu / прокси / Викиучебник / TheMealDB), если пользователь искал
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
          ] else if (_hasSearchedOnline && !_isSearchingOnline) ...[
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                child: Card(
                  color: cs.surfaceContainer,
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Text(
                      s.onlineSearchEmptyHint,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: cs.onSurfaceVariant,
                          ),
                    ),
                  ),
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
    final normTitle = item.title.trim().toLowerCase().replaceAll('ё', 'е');
    final isSaved = (recipe != null && provider.isRecipeAlreadySaved(recipe)) ||
        provider.recipes.any(
          (r) =>
              r.title.trim().toLowerCase().replaceAll('ё', 'е') == normTitle ||
              (item.sourceUrl != null &&
                  item.sourceUrl!.isNotEmpty &&
                  r.sourceUrl == item.sourceUrl),
        );
    final isSaving = _savingId == item.id;
    final mins = item.estimatedMinutes ?? recipe?.totalTimeMinutes ?? 0;

    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _openPreview(context, provider, item),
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
                    else if (item.photoUrl != null &&
                        item.photoUrl!.startsWith('http'))
                      ClipRRect(
                        borderRadius: BorderRadius.circular(ChefTokens.radiusSm),
                        child: Image.network(
                          item.photoUrl!,
                          fit: BoxFit.cover,
                          cacheWidth: 220,
                          errorBuilder: (_, _, _) => Container(
                            color: cs.surfaceContainerHigh,
                            child: const Icon(Icons.restaurant_rounded),
                          ),
                        ),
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
                      '${item.sourceName != 'ChefBook' ? '${item.sourceName} · ' : ''}'
                      '${item.localizedSubtitle(s.localeCode)}'
                      '${mins > 0 ? ' · ${ChefFormatters.formatDurationMinutes(mins, localeCode: s.localeCode)}' : ''}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                          ),
                          onPressed: () => _openPreview(context, provider, item),
                          icon: const Icon(
                            Icons.visibility_outlined,
                            size: 15,
                          ),
                          label: Text(
                            s.previewBtn,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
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
      ),
    );
  }
}
