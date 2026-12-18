import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/curated_search_catalog.dart';
import '../l10n/app_strings.dart';
import '../models/app_settings.dart';
import '../models/recipe.dart';
import '../models/recipe_card_payload.dart';
import '../providers/app_provider.dart';
import '../services/unit_converter_service.dart';
import '../theme/chef_theme.dart';
import '../utils/formatters.dart';
import '../widgets/recipe_cover.dart';
import 'recipe_detail_screen.dart';
import 'recipe_editor_screen.dart';

/// Экран предпросмотра рецепта из «Обзора», «Поиска в интернете» или полученной техкарты `.chefcard`
class RecipePreviewScreen extends StatefulWidget {
  final RecipeSearchResult item;
  final bool translateToRussian;
  final RecipeCardPayload? chefCard;

  const RecipePreviewScreen({
    super.key,
    required this.item,
    this.translateToRussian = false,
    this.chefCard,
  });

  factory RecipePreviewScreen.fromChefCard({
    Key? key,
    required RecipeCardPayload card,
  }) {
    return RecipePreviewScreen(
      key: key,
      chefCard: card,
      translateToRussian: false,
      item: RecipeSearchResult(
        id: card.recipe.id.isNotEmpty ? card.recipe.id : 'chefcard_preview',
        title: card.recipe.title,
        subtitle: card.recipe.description,
        sourceName: 'ChefBook Card',
        sourceUrl: card.recipe.sourceUrl ?? '',
        photoUrl: card.recipe.photoUrl,
        estimatedMinutes: card.recipe.totalTimeMinutes > 0
            ? card.recipe.totalTimeMinutes
            : null,
        prebuiltRecipe: card.recipe,
      ),
    );
  }

  @override
  State<RecipePreviewScreen> createState() => _RecipePreviewScreenState();
}

class _RecipePreviewScreenState extends State<RecipePreviewScreen> {
  Recipe? _recipe;
  bool _isLoading = false;
  bool _isSaving = false;
  bool _isTranslating = false;
  bool _translatedOnce = false;
  MeasurementSystem? _unitSystemOverride;
  String? _error;

  @override
  void initState() {
    super.initState();
    final prebuilt = widget.chefCard?.recipe ?? widget.item.prebuiltRecipe;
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

    try {
      final provider = context.read<AppProvider>();
      final result = await provider.searchService.resolveFullRecipe(
        widget.item,
        settings: provider.settings,
        importer: provider.importerService,
        aiService: provider.aiService,
        translateToTargetLanguage: widget.translateToRussian,
        targetLocale: provider.settings.localeCode,
      );

      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _recipe = result.recipe;
        _error = result.error;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _error = e.toString();
      });
    }
  }

  Future<void> _translatePreview(AppProvider provider, AppStrings s) async {
    final current = _recipe;
    if (current == null || _isTranslating) return;
    setState(() => _isTranslating = true);
    try {
      final res = await provider.translateRecipeToAppLanguage(current);
      if (!mounted) return;
      setState(() {
        _recipe = res.recipe;
        _translatedOnce = true;
        _isTranslating = false;
      });
      ScaffoldMessenger.of(context).clearSnackBars();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          persist: false,
          duration: const Duration(seconds: 4),
          content: Text(
            res.usedAi ? s.translatedWithAiSnack : s.translatedOfflineSnack,
          ),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _isTranslating = false);
    }
  }

  Recipe? _findExistingSaved(AppProvider provider, Recipe recipe) {
    if (widget.chefCard != null) return null;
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

    late final Recipe toSave;
    if (widget.chefCard != null) {
      final updatedCard = RecipeCardPayload(
        schemaVersion: widget.chefCard!.schemaVersion,
        sharedByChef: widget.chefCard!.sharedByChef,
        sharedAt: widget.chefCard!.sharedAt,
        recipe: current,
        subRecipes: widget.chefCard!.subRecipes,
        categories: widget.chefCard!.categories,
        tags: widget.chefCard!.tags,
      );
      toSave = await provider.importRecipeCard(updatedCard);
    } else {
      Recipe candidate = current;
      if (widget.item.sourceName == 'TheMealDB' &&
          widget.translateToRussian &&
          !_translatedOnce &&
          UnitConverterService.needsTranslation(
            current,
            provider.settings.localeCode,
          )) {
        final translated = await provider.translateRecipeToAppLanguage(current);
        candidate = translated.recipe.copyWith(isImported: true);
      }
      await provider.saveRecipe(candidate);
      toSave = candidate;
    }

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
    final activeUnitSystem =
        _unitSystemOverride ?? provider.settings.measurementSystem;
    final showTranslateBanner = !_translatedOnce &&
        UnitConverterService.needsTranslation(recipe, s.localeCode);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      children: [
        // Приветственный баннер при открытии техкарты `.chefcard` от другого шефа
        if (widget.chefCard != null) ...[
          Card(
            color: cs.primaryContainer,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.restaurant_menu_rounded,
                    color: cs.onPrimaryContainer,
                    size: 24,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          s.receivedChefCardGreeting(
                            widget.chefCard!.displayChefName,
                          ),
                          style:
                              Theme.of(context).textTheme.titleSmall?.copyWith(
                                    color: cs.onPrimaryContainer,
                                    fontWeight: FontWeight.w700,
                                  ),
                        ),
                        if (widget.chefCard!.subRecipes.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            s.receivedChefCardSubRecipes(
                              widget.chefCard!.subRecipes.length,
                            ),
                            style:
                                Theme.of(context).textTheme.bodySmall?.copyWith(
                                      color: cs.onPrimaryContainer
                                          .withValues(alpha: 0.85),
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
          const SizedBox(height: 12),
        ],

        // Плашка перевода, если язык рецепта отличается от языка приложения
        if (showTranslateBanner) ...[
          Card(
            color: cs.secondaryContainer.withValues(alpha: 0.7),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                children: [
                  Icon(
                    Icons.translate_rounded,
                    size: 20,
                    color: cs.onSecondaryContainer,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      s.translateBannerTitle,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: cs.onSecondaryContainer,
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.tonal(
                    onPressed: _isTranslating
                        ? null
                        : () => _translatePreview(provider, s),
                    child: Text(
                      _isTranslating
                          ? s.translatingMsg
                          : s.translateToAppLangBtn,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
        ],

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

        // Ингредиенты + переключатель г/cups
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(
              child: Text(
                s.ingredientsHeader(recipe.ingredients.length),
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: cs.primary,
                      letterSpacing: 0.6,
                    ),
              ),
            ),
            ActionChip(
              visualDensity: VisualDensity.compact,
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              padding: const EdgeInsets.symmetric(horizontal: 6),
              avatar: const Icon(Icons.straighten_rounded, size: 14),
              label: Text(
                activeUnitSystem.isImperial
                    ? s.unitsToggleImperial
                    : s.unitsToggleMetric,
                style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
              ),
              onPressed: () {
                setState(() {
                  _unitSystemOverride = activeUnitSystem.isImperial
                      ? MeasurementSystem.metric
                      : MeasurementSystem.imperial;
                });
              },
            ),
          ],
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
            clipBehavior: Clip.antiAlias,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Builder(
                builder: (context) {
                  final ingRows = <Widget>[];
                  String? prevIngSection;
                  for (var i = 0; i < recipe.ingredients.length; i++) {
                    final ing = recipe.ingredients[i];
                    final rawSec = ing.section?.trim();
                    final sec =
                        (rawSec == null || rawSec.isEmpty) ? null : rawSec;
                    if (sec != null && sec != prevIngSection) {
                      if (ingRows.isNotEmpty) {
                        ingRows.add(
                          Divider(
                            height: 1,
                            color: cs.outlineVariant.withValues(alpha: 0.45),
                          ),
                        );
                      }
                      ingRows.add(
                        Container(
                          width: double.infinity,
                          color: cs.surfaceContainerHighest.withValues(
                            alpha: 0.5,
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 6,
                          ),
                          child: Text(
                            sec,
                            style: Theme.of(context)
                                .textTheme
                                .labelMedium
                                ?.copyWith(
                                  color: cs.primary,
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                        ),
                      );
                    } else if (i > 0) {
                      ingRows.add(
                        Divider(
                          height: 1,
                          indent: 14,
                          endIndent: 14,
                          color: cs.outlineVariant.withValues(alpha: 0.45),
                        ),
                      );
                    }
                    prevIngSection = sec;

                    final converted = UnitConverterService.convertIngredient(
                      ingredient: ing,
                      scaledAmount: ing.amount,
                      targetSystem: activeUnitSystem,
                      localeCode: s.localeCode,
                      nutritionService: provider.nutritionService,
                    );
                    final qtyLabel = [
                      if (converted.displayAmount.isNotEmpty)
                        converted.displayAmount,
                      if (converted.unit.trim().isNotEmpty)
                        converted.unit.trim(),
                    ].join(' ');
                    ingRows.add(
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
                                ing.name,
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                            ),
                            if (qtyLabel.isNotEmpty) ...[
                              const SizedBox(width: 10),
                              Text(
                                qtyLabel,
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
                    );
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: ingRows,
                  );
                },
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
          Builder(
            builder: (context) {
              final stepCards = <Widget>[];
              String? prevStepSection;
              for (var i = 0; i < recipe.steps.length; i++) {
                final step = recipe.steps[i];
                final rawSec = step.section?.trim();
                final sec = (rawSec == null || rawSec.isEmpty) ? null : rawSec;
                if (sec != null && sec != prevStepSection) {
                  stepCards.add(
                    Padding(
                      padding: EdgeInsets.only(top: i == 0 ? 0 : 4, bottom: 6),
                      child: Text(
                        sec,
                        style: Theme.of(context).textTheme.labelMedium?.copyWith(
                              color: cs.primary,
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                    ),
                  );
                }
                prevStepSection = sec;
                stepCards.add(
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
                                  UnitConverterService.convertStepTemperatures(
                                    step.instruction,
                                    activeUnitSystem,
                                  ),
                                  style: Theme.of(context).textTheme.bodyMedium,
                                ),
                                if (step.timerSeconds != null &&
                                    step.timerSeconds! > 0) ...[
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
                                          (step.timerSeconds! / 60).ceil(),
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
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: stepCards,
              );
            },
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
