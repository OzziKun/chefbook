import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/curated_search_catalog.dart';
import '../l10n/app_strings.dart';
import '../models/recipe.dart';
import '../providers/app_provider.dart';
import '../theme/chef_theme.dart';
import '../utils/formatters.dart';
import '../widgets/recipe_cover.dart';
import 'recipe_detail_screen.dart';
import 'recipe_editor_screen.dart';

/// Экран предпросмотра рецепта из «Обзора» или «Поиска в интернете» ДО добавления в книгу
class RecipePreviewScreen extends StatefulWidget {
  final RecipeSearchResult item;
  final bool translateToRussian;

  const RecipePreviewScreen({
    super.key,
    required this.item,
    this.translateToRussian = true,
  });

  @override
  State<RecipePreviewScreen> createState() => _RecipePreviewScreenState();
}

class _RecipePreviewScreenState extends State<RecipePreviewScreen> {
  Recipe? _recipe;
  bool _isLoading = false;
  bool _isSaving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final prebuilt = widget.item.prebuiltRecipe;
    if (prebuilt != null) {
      _recipe = prebuilt;
    } else {
      _loadPreview();
    }
  }

  Future<void> _loadPreview() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    final provider = context.read<AppProvider>();
    final result = await provider.searchService.resolveFullRecipe(
      widget.item,
      settings: provider.settings,
      importer: provider.importerService,
      aiService: provider.aiService,
      translateToRussian: widget.translateToRussian,
    );

    if (!mounted) return;
    setState(() {
      _isLoading = false;
      _recipe = result.recipe;
      _error = result.error;
    });
  }

  Recipe? _findExistingSaved(AppProvider provider, Recipe recipe) {
    final normTitle =
        recipe.title.trim().toLowerCase().replaceAll('ё', 'е');
    for (final existing in provider.recipes) {
      if (existing.id == recipe.id) return existing;
      if (existing.title.trim().toLowerCase().replaceAll('ё', 'е') ==
          normTitle) {
        return existing;
      }
      if (recipe.sourceUrl != null &&
          recipe.sourceUrl!.isNotEmpty &&
          existing.sourceUrl == recipe.sourceUrl) {
        return existing;
      }
    }
    return null;
  }

  Future<void> _saveToBook(AppProvider provider, AppStrings s) async {
    final current = _recipe;
    if (current == null || _isSaving) return;

    final existing = _findExistingSaved(provider, current);
    if (existing != null) {
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => RecipeDetailScreen(recipeId: existing.id),
        ),
      );
      return;
    }

    HapticFeedback.selectionClick();
    setState(() => _isSaving = true);

    Recipe toSave = current;
    if (widget.item.sourceName == 'TheMealDB' &&
        widget.translateToRussian &&
        provider.settings.hasAiKey) {
      final translated = await provider.aiService.translateRecipeToRussian(
        recipe: current,
        settings: provider.settings,
      );
      if (translated != null) {
        toSave = translated.copyWith(isImported: true);
      }
    }

    await provider.saveRecipe(toSave);
    if (!mounted) return;
    setState(() {
      _recipe = toSave;
      _isSaving = false;
    });

    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        persist: false,
        duration: const Duration(seconds: 4),
        content: Text(s.savedSnack(toSave.title)),
        action: SnackBarAction(
          label: s.open,
          onPressed: () {
            Navigator.of(context).pushReplacement(
              MaterialPageRoute<void>(
                builder: (_) => RecipeDetailScreen(recipeId: toSave.id),
              ),
            );
          },
        ),
      ),
    );
  }

  Future<void> _openInEditor(AppStrings s) async {
    final current = _recipe;
    if (current == null) return;
    final saved = await Navigator.of(context).push<Recipe>(
      MaterialPageRoute<Recipe>(
        builder: (_) => RecipeEditorScreen(initialRecipe: current),
      ),
    );
    if (saved != null && mounted) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => RecipeDetailScreen(recipeId: saved.id),
        ),
      );
    }
  }

  Future<void> _openExternalUrl(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final s = AppStrings.forCode(provider.settings.localeCode);
    final cs = Theme.of(context).colorScheme;
    final sourceUrl = _recipe?.sourceUrl ?? widget.item.sourceUrl;
    final existing =
        _recipe != null ? _findExistingSaved(provider, _recipe!) : null;

    return Scaffold(
      appBar: AppBar(
        title: Text(s.previewScreenTitle),
        actions: [
          if (sourceUrl != null && sourceUrl.startsWith('http'))
            IconButton(
              tooltip: s.openOriginalSite,
              icon: const Icon(Icons.open_in_new_rounded),
              onPressed: () => _openExternalUrl(sourceUrl),
            ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 820),
          child: _buildBody(context, provider, s, cs, sourceUrl),
        ),
      ),
      bottomNavigationBar: _recipe == null
          ? null
          : SafeArea(
              child: Container(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                decoration: BoxDecoration(
                  color: cs.surface,
                  border: Border(
                    top: BorderSide(color: cs.outlineVariant.withValues(alpha: 0.6)),
                  ),
                ),
                child: Center(
                  heightFactor: 1,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 820),
                    child: existing != null
                        ? SizedBox(
                            width: double.infinity,
                            height: 48,
                            child: FilledButton.icon(
                              onPressed: () {
                                Navigator.of(context).pushReplacement(
                                  MaterialPageRoute<void>(
                                    builder: (_) => RecipeDetailScreen(
                                      recipeId: existing.id,
                                    ),
                                  ),
                                );
                              },
                              icon: const Icon(Icons.check_circle_rounded),
                              label: Text(s.openInMyBook),
                            ),
                          )
                        : Row(
                            children: [
                              Expanded(
                                child: SizedBox(
                                  height: 48,
                                  child: OutlinedButton.icon(
                                    onPressed: _isSaving
                                        ? null
                                        : () => _openInEditor(s),
                                    icon: const Icon(
                                      Icons.edit_outlined,
                                      size: 18,
                                    ),
                                    label: Text(
                                      s.toEditorBtn,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                flex: 2,
                                child: SizedBox(
                                  height: 48,
                                  child: FilledButton.icon(
                                    onPressed: _isSaving
                                        ? null
                                        : () => _saveToBook(provider, s),
                                    icon: _isSaving
                                        ? const SizedBox(
                                            width: 16,
                                            height: 16,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: Colors.white,
                                            ),
                                          )
                                        : const Icon(
                                            Icons.bookmark_add_rounded,
                                            size: 19,
                                          ),
                                    label: Text(
                                      s.addToMyBook,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                  ),
                ),
              ),
            ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    AppProvider provider,
    AppStrings s,
    ColorScheme cs,
    String? sourceUrl,
  ) {
    if (_isLoading) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 18),
            Text(
              widget.item.localizedTitle(s.localeCode),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 6),
            Text(
              '${widget.item.sourceName} · ${s.loadingPreviewMsg}',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: cs.onSurfaceVariant,
                  ),
            ),
          ],
        ),
      );
    }

    if (_recipe == null) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.cloud_off_rounded, size: 48, color: cs.outline),
            const SizedBox(height: 14),
            Text(
              s.previewLoadErrorTitle,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: cs.onSurfaceVariant,
                    ),
              ),
            ],
            const SizedBox(height: 18),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              alignment: WrapAlignment.center,
              children: [
                FilledButton.tonalIcon(
                  onPressed: _loadPreview,
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: Text(s.retryBtn),
                ),
                if (sourceUrl != null && sourceUrl.startsWith('http'))
                  OutlinedButton.icon(
                    onPressed: () => _openExternalUrl(sourceUrl),
                    icon: const Icon(Icons.open_in_new_rounded, size: 18),
                    label: Text(s.openOriginalSite),
                  ),
              ],
            ),
          ],
        ),
      );
    }

    final recipe = _recipe!;
    final nutrition = provider.getRecipeNutrition(recipe);
    final totalMins = recipe.totalTimeMinutes > 0
        ? recipe.totalTimeMinutes
        : (widget.item.estimatedMinutes ?? 0);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      children: [
        // Обложка с бейджем источника
        SizedBox(
          height: 220,
          child: Stack(
            fit: StackFit.expand,
            children: [
              RecipeCover(
                recipe: recipe,
                iconSize: 48,
                cacheWidth: 900,
                borderRadius: BorderRadius.circular(ChefTokens.radiusCard),
              ),
              Positioned(
                top: 10,
                left: 10,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.68),
                    borderRadius: BorderRadius.circular(ChefTokens.radiusPill),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.visibility_rounded,
                        size: 14,
                        color: Colors.white,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        '${s.previewBadge} · ${widget.item.sourceName}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Название и описание
        Text(
          recipe.title,
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        if (recipe.description.trim().isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            recipe.description.trim(),
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: cs.onSurfaceVariant,
                ),
          ),
        ],
        const SizedBox(height: 12),

        // Метрики
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (totalMins > 0)
              _MetaChip(
                icon: Icons.schedule_rounded,
                label: ChefFormatters.formatDurationMinutes(
                  totalMins,
                  localeCode: s.localeCode,
                ),
              ),
            _MetaChip(
              icon: Icons.restaurant_rounded,
              label: ChefFormatters.servingsCount(
                recipe.servings,
                localeCode: s.localeCode,
              ),
            ),
            if (recipe.ingredients.isNotEmpty)
              _MetaChip(
                icon: Icons.shopping_basket_outlined,
                label: ChefFormatters.ingredientsCount(
                  recipe.ingredients.length,
                  localeCode: s.localeCode,
                ),
              ),
            if (recipe.steps.isNotEmpty)
              _MetaChip(
                icon: Icons.format_list_numbered_rounded,
                label: ChefFormatters.stepsCount(
                  recipe.steps.length,
                  localeCode: s.localeCode,
                ),
              ),
            if (nutrition.perServing.calories > 0)
              _MetaChip(
                icon: Icons.local_fire_department_outlined,
                label:
                    '~${nutrition.perServing.calories.round()} ${s.kcalUnit}',
              ),
          ],
        ),

        // Ингредиенты
        const SizedBox(height: 18),
        Text(
          s.ingredientsHeader(recipe.ingredients.length),
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: cs.primary,
                letterSpacing: 0.6,
              ),
        ),
        const SizedBox(height: 8),
        if (recipe.ingredients.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Text(
                s.noIngredientsFound,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: cs.onSurfaceVariant,
                    ),
              ),
            ),
          )
        else
          Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(
                children: [
                  for (var i = 0; i < recipe.ingredients.length; i++) ...[
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 9,
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Container(
                              width: 6,
                              height: 6,
                              decoration: BoxDecoration(
                                color: cs.primary,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              recipe.ingredients[i].name,
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                          ),
                          if (recipe.ingredients[i].amount > 0 ||
                              recipe.ingredients[i].unit.trim().isNotEmpty) ...[
                            const SizedBox(width: 10),
                            Text(
                              [
                                if (recipe.ingredients[i].amount > 0)
                                  ChefFormatters.formatNumber(
                                    recipe.ingredients[i].amount,
                                  ),
                                if (recipe.ingredients[i].unit.trim().isNotEmpty)
                                  recipe.ingredients[i].unit.trim(),
                              ].join(' '),
                              style: Theme.of(context)
                                  .textTheme
                                  .bodyMedium
                                  ?.copyWith(
                                    fontWeight: FontWeight.w600,
                                    color: cs.primary,
                                  ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (i < recipe.ingredients.length - 1)
                      Divider(
                        height: 1,
                        indent: 14,
                        endIndent: 14,
                        color: cs.outlineVariant.withValues(alpha: 0.45),
                      ),
                  ],
                ],
              ),
            ),
          ),

        // Шаги приготовления
        const SizedBox(height: 18),
        Text(
          s.stepsHeader(
            ChefFormatters.stepsCount(
              recipe.steps.length,
              localeCode: s.localeCode,
            ),
          ),
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: cs.primary,
                letterSpacing: 0.6,
              ),
        ),
        const SizedBox(height: 8),
        if (recipe.steps.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Text(
                s.noStepsFound,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: cs.onSurfaceVariant,
                    ),
              ),
            ),
          )
        else
          for (var i = 0; i < recipe.steps.length; i++)
            Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 28,
                      height: 28,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: cs.primaryContainer,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '${i + 1}',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: cs.onPrimaryContainer,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            recipe.steps[i].instruction,
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                          if (recipe.steps[i].timerSeconds != null &&
                              recipe.steps[i].timerSeconds! > 0) ...[
                            const SizedBox(height: 6),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.timer_outlined,
                                  size: 14,
                                  color: cs.secondary,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  ChefFormatters.formatDurationMinutes(
                                    (recipe.steps[i].timerSeconds! / 60).ceil(),
                                    localeCode: s.localeCode,
                                  ),
                                  style: Theme.of(context)
                                      .textTheme
                                      .labelSmall
                                      ?.copyWith(color: cs.secondary),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

        if (sourceUrl != null && sourceUrl.startsWith('http')) ...[
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => _openExternalUrl(sourceUrl),
              icon: const Icon(Icons.open_in_new_rounded, size: 17),
              label: Text(s.openOriginalSite),
            ),
          ),
        ],
      ],
    );
  }
}

class _MetaChip extends StatelessWidget {
  final IconData icon;
  final String label;

  const _MetaChip({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(ChefTokens.radiusPill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: cs.primary),
          const SizedBox(width: 5),
          Text(
            label,
            style: Theme.of(context).textTheme.labelMedium,
          ),
        ],
      ),
    );
  }
}
