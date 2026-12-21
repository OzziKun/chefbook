import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:uuid/uuid.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../l10n/app_strings.dart';
import '../models/app_settings.dart';
import '../models/ingredient.dart';
import '../models/kitchen_timer.dart';
import '../models/meal_plan_entry.dart';
import '../models/nutrition_info.dart';
import '../models/recipe.dart';
import '../models/recipe_step.dart';
import '../providers/app_provider.dart';
import '../providers/timer_provider.dart';
import '../services/unit_converter_service.dart';
import '../theme/chef_theme.dart';
import '../utils/file_export_helper.dart';
import '../utils/formatters.dart';
import '../widgets/active_timer_bar.dart';
import '../widgets/food_photo_studio_sheet.dart';
import '../widgets/macro_card.dart';
import '../widgets/recipe_cover.dart';
import '../widgets/viral_recipe_share_sheet.dart';
import 'hands_free_cook_screen.dart';
import 'recipe_editor_screen.dart';

enum _ScaleMode { servings, weightGrams }

/// Экран техкарты рецепта с живым пересчётом порций/веса, БЖУ, вложенными ЗАГОТОВКАМИ и изолированными таймерами
class RecipeDetailScreen extends StatefulWidget {
  final String recipeId;
  final double? initialTargetWeightGrams;

  const RecipeDetailScreen({
    super.key,
    required this.recipeId,
    this.initialTargetWeightGrams,
  });

  /// Структурированный формат рецепта для Telegram / WhatsApp / Instagram
  static String formatRecipeShareText(
    Recipe recipe,
    NutritionCalculationResult nutrition,
    AppStrings s, {
    double scaleFactor = 1.0,
  }) =>
      _RecipeDetailScreenState.formatRecipeShareText(
        recipe,
        nutrition,
        s,
        scaleFactor: scaleFactor,
      );

  @override
  State<RecipeDetailScreen> createState() => _RecipeDetailScreenState();
}

class _RecipeDetailScreenState extends State<RecipeDetailScreen> {
  static const _uuid = Uuid();

  _ScaleMode _scaleMode = _ScaleMode.servings;
  double _scaleFactor = 1.0;
  bool _cookMode = false;
  bool _homeMacrosExpanded = false;
  bool _initializedScale = false;
  MeasurementSystem? _unitSystemOverride;
  bool _isTranslating = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<AppProvider>().recordRecipeView(widget.recipeId);
    });
  }

  @override
  void dispose() {
    if (_cookMode) {
      unawaited(_setWakeLock(false));
    }
    super.dispose();
  }

  Future<void> _setWakeLock(bool enable) async {
    try {
      if (enable) {
        await WakelockPlus.enable();
      } else {
        await WakelockPlus.disable();
      }
    } catch (_) {
      // Безопасный фолбэк в тестах и на неподдерживаемых платформах
    }
  }

  void _initScaleIfNeeded(Recipe recipe, double baseYieldGrams) {
    if (_initializedScale) return;
    _initializedScale = true;
    if (widget.initialTargetWeightGrams != null &&
        widget.initialTargetWeightGrams! > 0 &&
        baseYieldGrams > 0) {
      _scaleMode = _ScaleMode.weightGrams;
      _scaleFactor = (widget.initialTargetWeightGrams! / baseYieldGrams)
          .clamp(0.05, 50.0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final s = AppStrings.forCode(provider.settings.localeCode);
    final recipe = provider.getRecipeById(widget.recipeId);
    if (recipe == null) {
      return Scaffold(
        appBar: AppBar(title: Text(s.recipeNotFound)),
        body: Center(child: Text(s.recipeDeleted)),
      );
    }

    final cs = Theme.of(context).colorScheme;
    final sem = ChefSemanticColors.of(context);
    final nutrition = provider.getRecipeNutrition(recipe);
    final baseYield = nutrition.effectiveYieldGrams > 0
        ? nutrition.effectiveYieldGrams
        : (recipe.targetYieldGrams ?? 400.0);
    _initScaleIfNeeded(recipe, baseYield);

    final currentServings = recipe.servings * _scaleFactor;
    final currentWeightGrams = baseYield * _scaleFactor;
    final isWide = MediaQuery.sizeOf(context).width >= 860;
    final timeStr = ChefFormatters.formatDurationMinutes(
      recipe.totalTimeMinutes,
      localeCode: s.localeCode,
    );

    final ingredientsSection = _buildIngredientsSection(
      context,
      provider,
      recipe,
      sem,
      s,
    );
    final stepsSection = _buildStepsSection(
      context,
      provider,
      recipe,
      sem,
      s,
    );

    return Scaffold(
      bottomNavigationBar: const ActiveTimerBar(),
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 256,
            pinned: true,
            stretch: true,
            backgroundColor: cs.surface,
            leading: _OverlayCircleButton(
              icon: Icons.arrow_back_rounded,
              tooltip: s.backTooltip,
              onPressed: () => Navigator.pop(context),
            ),
            actions: [
              _OverlayCircleButton(
                icon: _cookMode
                    ? Icons.wb_sunny_rounded
                    : Icons.wb_sunny_outlined,
                tooltip: _cookMode ? s.exitCookMode : s.cookMode,
                accentColor: _cookMode ? cs.primary : null,
                onPressed: () {
                  HapticFeedback.selectionClick();
                  setState(() => _cookMode = !_cookMode);
                  unawaited(_setWakeLock(_cookMode));
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      duration: const Duration(seconds: 2),
                      content: Text(
                        _cookMode ? s.cookModeOnMsg : s.cookModeOffMsg,
                      ),
                    ),
                  );
                },
              ),
              _OverlayCircleButton(
                icon: recipe.isFavorite
                    ? Icons.favorite_rounded
                    : Icons.favorite_border_rounded,
                tooltip: s.favoriteTooltip,
                accentColor: recipe.isFavorite ? sem.favorite : null,
                onPressed: () => provider.toggleFavorite(recipe.id),
              ),
              _OverlayCircleButton(
                icon: Icons.edit_rounded,
                tooltip: s.editTooltip,
                onPressed: () => _openEditor(context, recipe),
              ),
              PopupMenuButton<String>(
                icon: Container(
                  width: 38,
                  height: 38,
                  decoration: const BoxDecoration(
                    color: ChefPalette.photoPillScrim,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.more_vert_rounded,
                      color: Colors.white, size: 20),
                ),
                onSelected: (value) async {
                  if (value == 'shopping') {
                    await _showAddToShoppingSheet(
                      context,
                      provider,
                      recipe,
                      s,
                    );
                  } else if (value == 'calendar') {
                    await _showAddToCalendarDialog(
                      context,
                      provider,
                      recipe,
                      currentServings.round().clamp(1, 200),
                      s,
                    );
                  } else if (value == 'translate') {
                    await _translateCurrentRecipe(
                      context,
                      provider,
                      recipe,
                      s,
                    );
                  } else if (value == 'duplicate') {
                    final copy = await provider.duplicateRecipe(recipe);
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(s.copyCreatedMsg(copy.title))),
                    );
                  } else if (value == 'viral_share') {
                    await ViralRecipeShareSheet.show(
                      context,
                      recipe: recipe,
                      scaleFactor: _scaleFactor,
                    );
                  } else if (value == 'ai_studio') {
                    await FoodPhotoStudioSheet.show(
                      context,
                      recipe: recipe,
                      scaleFactor: _scaleFactor,
                    );
                  } else if (value == 'share_card') {
                    await _shareChefCard(context, provider, recipe, s);
                  } else if (value == 'share_text') {
                    await _shareRecipeText(recipe, nutrition, s);
                  } else if (value == 'delete') {
                    final confirmed =
                        await _confirmDelete(context, recipe.title, s);
                    if (confirmed == true && context.mounted) {
                      await provider.deleteRecipe(recipe.id);
                      if (context.mounted) Navigator.pop(context);
                    }
                  }
                },
                itemBuilder: (_) => [
                  PopupMenuItem(
                    value: 'shopping',
                    child: ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.shopping_cart_outlined),
                      title: Text(s.toShopping),
                    ),
                  ),
                  PopupMenuItem(
                    value: 'calendar',
                    child: ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.calendar_month_outlined),
                      title: Text(s.toCalendar),
                    ),
                  ),
                  PopupMenuItem(
                    value: 'translate',
                    child: ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.translate_rounded),
                      title: Text(s.translateRecipeMenu),
                    ),
                  ),
                  PopupMenuItem(
                    value: 'ai_studio',
                    child: ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.auto_awesome_rounded, color: cs.primary),
                      title: Text(
                        s.isEn
                            ? 'AI Photo Studio (Before/After)'
                            : 'ИИ-фото студия (До/После)',
                      ),
                    ),
                  ),
                  const PopupMenuDivider(),
                  PopupMenuItem(
                    value: 'duplicate',
                    child: ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.copy_rounded),
                      title: Text(s.duplicateCard),
                    ),
                  ),
                  PopupMenuItem(
                    value: 'viral_share',
                    child: ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.rocket_launch_rounded, color: cs.primary),
                      title: Text(
                        s.isEn
                            ? 'Easy, catch! Story & Link'
                            : 'ИЗИ-карточка / Stories',
                      ),
                    ),
                  ),
                  PopupMenuItem(
                    value: 'share_card',
                    child: ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.badge_outlined),
                      title: Text(s.shareChefCardTitle),
                    ),
                  ),
                  PopupMenuItem(
                    value: 'share_text',
                    child: ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.notes_rounded),
                      title: Text(s.shareAsTextTitle),
                    ),
                  ),
                  const PopupMenuDivider(),
                  PopupMenuItem(
                    value: 'delete',
                    child: ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading:
                          Icon(Icons.delete_outline_rounded, color: cs.error),
                      title: Text(s.deleteRecipe,
                          style: TextStyle(color: cs.error)),
                    ),
                  ),
                ],
              ),
            ],
            flexibleSpace: FlexibleSpaceBar(
              background: Stack(
                fit: StackFit.expand,
                children: [
                  Hero(
                    tag: 'recipe_cover_${recipe.id}',
                    child: RecipeCover(
                      recipe: recipe,
                      iconSize: 64,
                      cacheWidth: 960,
                    ),
                  ),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Color(0x66000000),
                          Colors.transparent,
                          Color(0xB8121216),
                        ],
                        stops: [0.0, 0.45, 1.0],
                      ),
                    ),
                  ),
                  Positioned(
                    left: 16,
                    right: 16,
                    bottom: 14,
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        if (recipe.isPrep) const PrepBadge(overlayStyle: true),
                        if (timeStr.isNotEmpty)
                          _HeroPill(icon: Icons.schedule_rounded, label: timeStr),
                        _HeroPill(
                          icon: Icons.restaurant_menu_rounded,
                          label: ChefFormatters.servingsShort(
                            currentServings,
                            localeCode: s.localeCode,
                          ),
                        ),
                        if (currentWeightGrams > 0)
                          _HeroPill(
                            icon: Icons.scale_rounded,
                            label: ChefFormatters.formatWeightCompact(
                              currentWeightGrams,
                              localeCode: s.localeCode,
                            ),
                          ),
                        if (_cookMode)
                          _HeroPill(
                            icon: Icons.wb_sunny_rounded,
                            label: s.screenAwakePill,
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          SliverToBoxAdapter(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1120),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Заголовок и чипы категорий/меток
                      Text(
                        recipe.title,
                        style: Theme.of(context).textTheme.headlineMedium,
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final cid in recipe.categoryIds)
                            if (provider.categories.any((c) => c.id == cid))
                              Chip(
                                visualDensity: VisualDensity.compact,
                                label: Text(
                                  s.categoryName(
                                    cid,
                                    provider.categories
                                        .firstWhere((c) => c.id == cid)
                                        .name,
                                  ),
                                ),
                              ),
                          for (final tid in recipe.tagIds)
                            if (provider.tags.any((t) => t.id == tid))
                              Chip(
                                visualDensity: VisualDensity.compact,
                                label: Text(
                                  '#${provider.tags.firstWhere((t) => t.id == tid).name}',
                                ),
                              ),
                        ],
                      ),

                      if (recipe.description.trim().isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Text(
                          recipe.description,
                          style:
                              Theme.of(context).textTheme.bodyMedium?.copyWith(
                                    color: cs.onSurfaceVariant,
                                  ),
                        ),
                      ],

                      if (recipe.sourceUrl != null &&
                          recipe.sourceUrl!.trim().isNotEmpty) ...[
                        const SizedBox(height: 8),
                        InkWell(
                          onTap: () => launchUrl(
                            Uri.parse(recipe.sourceUrl!),
                            mode: LaunchMode.externalApplication,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.link_rounded,
                                  size: 16, color: cs.primary),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  recipe.sourceUrl!,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: cs.primary,
                                    decoration: TextDecoration.underline,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],

                      // Предложение перевести техкарту, если её язык отличается от языка приложения
                      if (UnitConverterService.needsTranslation(
                        recipe,
                        s.localeCode,
                      )) ...[
                        const SizedBox(height: 12),
                        Card(
                          color: cs.secondaryContainer.withValues(alpha: 0.72),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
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
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodyMedium
                                        ?.copyWith(
                                          color: cs.onSecondaryContainer,
                                          fontWeight: FontWeight.w600,
                                        ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                FilledButton.tonal(
                                  onPressed: _isTranslating
                                      ? null
                                      : () => _translateCurrentRecipe(
                                            context,
                                            provider,
                                            recipe,
                                            s,
                                          ),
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
                      ],

                      const SizedBox(height: 14),

                      // Главные виральные действия v2.0: Готовка без рук + «ИЗИ, лови!»
                      Row(
                        children: [
                          Expanded(
                            child: FilledButton.icon(
                              key: const Key('open_hands_free_cook_btn'),
                              onPressed: () {
                                HapticFeedback.selectionClick();
                                Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => HandsFreeCookScreen(
                                      recipe: recipe,
                                      scaleFactor: _scaleFactor,
                                    ),
                                  ),
                                );
                              },
                              icon: const Icon(Icons.mic_rounded, size: 18),
                              label: Text(
                                s.isEn ? 'Hands-free' : 'Без рук',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: FilledButton.tonalIcon(
                              key: const Key('open_viral_share_btn'),
                              onPressed: () => ViralRecipeShareSheet.show(
                                context,
                                recipe: recipe,
                                scaleFactor: _scaleFactor,
                              ),
                              icon: const Icon(
                                Icons.rocket_launch_rounded,
                                size: 18,
                              ),
                              label: Text(
                                s.isEn ? 'Easy, catch!' : 'ИЗИ, лови!',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 14),

                      // Виджет живого пересчёта порций и веса в граммах (Live Scaler)
                      _buildLiveScalerCard(
                        context,
                        recipe,
                        baseYield,
                        currentServings,
                        currentWeightGrams,
                        provider.settings.isProMode,
                        s,
                      ),

                      if (provider.settings.isProMode &&
                          recipe.ingredients.any((i) => i.hasLosses) &&
                          nutrition.totalRawWeightGrams > 0) ...[
                        const SizedBox(height: 10),
                        _buildLossBreakdownCard(context, nutrition, s),
                      ],

                      const SizedBox(height: 14),

                      // Карточка БЖУ и калорийности (в Home-режиме компактная с раскрытием)
                      if (provider.settings.isHomeMode && !_homeMacrosExpanded)
                        Card(
                          child: ListTile(
                            dense: true,
                            leading: Icon(
                              Icons.local_fire_department_outlined,
                              color: cs.primary,
                            ),
                            title: Text(
                              '${nutrition.perServing.calories.round()} ${s.kcalUnit} · '
                              '${s.pShort} ${ChefFormatters.formatNumber(nutrition.perServing.protein)} / '
                              '${s.fShort} ${ChefFormatters.formatNumber(nutrition.perServing.fat)} / '
                              '${s.cShort} ${ChefFormatters.formatNumber(nutrition.perServing.carbs)}',
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  s.expandMacrosHint,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: cs.primary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Icon(
                                  Icons.chevron_right_rounded,
                                  size: 18,
                                  color: cs.primary,
                                ),
                              ],
                            ),
                            onTap: () =>
                                setState(() => _homeMacrosExpanded = true),
                          ),
                        )
                      else
                        MacroSummaryCard(
                          result: nutrition,
                          scaleFactor: _scaleFactor,
                          onResolveMissing: nutrition.unmatchedNames.isNotEmpty
                              ? () => _showResolveNutritionSheet(
                                    context,
                                    provider,
                                    nutrition.unmatchedNames,
                                    s,
                                  )
                              : null,
                          onEditManual: () => _showManualNutritionDialog(
                            context,
                            provider,
                            recipe,
                            nutrition.per100g,
                            s,
                          ),
                        ),

                      const SizedBox(height: 22),

                      if (isWide)
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(flex: 5, child: ingredientsSection),
                            const SizedBox(width: 20),
                            Expanded(flex: 7, child: stepsSection),
                          ],
                        )
                      else ...[
                        ingredientsSection,
                        const SizedBox(height: 24),
                        stepsSection,
                      ],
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

  Widget _buildLossBreakdownCard(
    BuildContext context,
    NutritionCalculationResult nutrition,
    AppStrings s,
  ) {
    final cs = Theme.of(context).colorScheme;
    final brutto = nutrition.totalRawWeightGrams * _scaleFactor;
    final netto = nutrition.totalNettoWeightGrams * _scaleFactor;
    final cooked = nutrition.effectiveYieldGrams * _scaleFactor;

    Widget pill(String label, double grams, Color color) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: cs.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(ChefTokens.radiusPill),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '$label: ',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            Text(
              ChefFormatters.formatWeightCompact(
                grams,
                localeCode: s.localeCode,
              ),
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: color,
                fontFeatures: ChefTextStyles.tabular,
              ),
            ),
          ],
        ),
      );
    }

    return Wrap(
      spacing: 8,
      runSpacing: 6,
      children: [
        pill(s.bruttoLabel, brutto, cs.onSurface),
        pill(s.nettoLabel, netto, cs.secondary),
        pill(s.cookedYieldLabel, cooked, cs.primary),
      ],
    );
  }

  Widget _buildLiveScalerCard(
    BuildContext context,
    Recipe recipe,
    double baseYieldGrams,
    double currentServings,
    double currentWeightGrams,
    bool isProMode,
    AppStrings s,
  ) {
    final cs = Theme.of(context).colorScheme;
    final isScaled = (_scaleFactor - 1.0).abs() > 0.01;
    final effectiveMode = isProMode ? _scaleMode : _ScaleMode.servings;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Flexible(
                  child: Text(
                    isProMode ? s.scalerHeader : s.servingsFieldLabel.toUpperCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          letterSpacing: 0.6,
                          color: cs.onSurfaceVariant,
                        ),
                  ),
                ),
                const SizedBox(width: 6),
                if (isScaled)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: cs.primary,
                      borderRadius: BorderRadius.circular(ChefTokens.radiusPill),
                    ),
                    child: Text(
                      '×${ChefFormatters.formatNumber(_scaleFactor)}',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: cs.onPrimary,
                        fontFeatures: ChefTextStyles.tabular,
                      ),
                    ),
                  ),
                if (isScaled) ...[
                  const SizedBox(width: 4),
                  TextButton(
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    onPressed: () => setState(() => _scaleFactor = 1.0),
                    child: Text(s.reset),
                  ),
                ],
              ],
            ),
            if (isProMode) ...[
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: SegmentedButton<_ScaleMode>(
                  showSelectedIcon: false,
                  segments: [
                    ButtonSegment(
                      value: _ScaleMode.servings,
                      icon: const Icon(Icons.restaurant_menu_rounded, size: 16),
                      label: Text(s.byServings),
                    ),
                    ButtonSegment(
                      value: _ScaleMode.weightGrams,
                      icon: const Icon(Icons.scale_rounded, size: 16),
                      label: Text(s.byWeightGrams),
                    ),
                  ],
                  selected: {effectiveMode},
                  onSelectionChanged: (sel) =>
                      setState(() => _scaleMode = sel.first),
                ),
              ),
            ],
            const SizedBox(height: 14),

            Row(
              children: [
                SizedBox(
                  width: 48,
                  height: 48,
                  child: FilledButton.tonal(
                    style: FilledButton.styleFrom(
                      padding: EdgeInsets.zero,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(ChefTokens.radiusSm),
                      ),
                    ),
                    onPressed: () => _stepScale(
                      delta: -1,
                      recipe: recipe,
                      baseYieldGrams: baseYieldGrams,
                    ),
                    child: const Icon(Icons.remove_rounded),
                  ),
                ),
                Expanded(
                  child: InkWell(
                    onTap: () => _promptDirectScaleInput(
                      context,
                      recipe,
                      baseYieldGrams,
                      s,
                    ),
                    borderRadius: BorderRadius.circular(ChefTokens.radiusSm),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Column(
                        children: [
                          Text(
                            _scaleMode == _ScaleMode.servings
                                ? '${ChefFormatters.servingsShort(currentServings, localeCode: s.localeCode)} · ${ChefFormatters.formatWeightCompact(currentWeightGrams, localeCode: s.localeCode)}'
                                : '${ChefFormatters.formatWeightCompact(currentWeightGrams, localeCode: s.localeCode)} · ${ChefFormatters.servingsShort(currentServings, localeCode: s.localeCode)}',
                            textAlign: TextAlign.center,
                            style: ChefTextStyles.weightHero(context),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            s.tapForExactInput,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                SizedBox(
                  width: 48,
                  height: 48,
                  child: FilledButton.tonal(
                    style: FilledButton.styleFrom(
                      padding: EdgeInsets.zero,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(ChefTokens.radiusSm),
                      ),
                    ),
                    onPressed: () => _stepScale(
                      delta: 1,
                      recipe: recipe,
                      baseYieldGrams: baseYieldGrams,
                    ),
                    child: const Icon(Icons.add_rounded),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 12),

            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final mult in const [0.5, 1.0, 2.0, 3.0])
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(
                          mult == 1.0
                              ? s.baseMultiplier
                              : '×${ChefFormatters.formatNumber(mult)}',
                        ),
                        selected: (_scaleFactor - mult).abs() < 0.01,
                        onSelected: (_) => setState(() => _scaleFactor = mult),
                      ),
                    ),
                  if (baseYieldGrams > 0)
                    for (final targetG in const [500.0, 1000.0])
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ActionChip(
                          label: Text(
                            targetG == 1000.0
                                ? (s.isEn ? '1 kg' : '1 кг')
                                : '${targetG.round()} ${s.gUnit}',
                          ),
                          onPressed: () {
                            setState(() {
                              _scaleMode = _ScaleMode.weightGrams;
                              _scaleFactor = (targetG / baseYieldGrams)
                                  .clamp(0.05, 50.0);
                            });
                          },
                        ),
                      ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _stepScale({
    required int delta,
    required Recipe recipe,
    required double baseYieldGrams,
  }) {
    setState(() {
      if (_scaleMode == _ScaleMode.servings) {
        final nextServings =
            (recipe.servings * _scaleFactor + delta).clamp(0.5, 200.0);
        _scaleFactor = nextServings / recipe.servings;
      } else {
        final stepG = baseYieldGrams >= 1000 ? 100.0 : 50.0;
        final nextWeight = (baseYieldGrams * _scaleFactor + delta * stepG)
            .clamp(50.0, 50000.0);
        _scaleFactor = nextWeight / baseYieldGrams;
      }
    });
  }

  Future<void> _promptDirectScaleInput(
    BuildContext context,
    Recipe recipe,
    double baseYieldGrams,
    AppStrings s,
  ) async {
    final isWeight = _scaleMode == _ScaleMode.weightGrams;
    final currentVal = isWeight
        ? (baseYieldGrams * _scaleFactor).round().toString()
        : ChefFormatters.formatNumber(recipe.servings * _scaleFactor);
    final ctrl = TextEditingController(text: currentVal);

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isWeight ? s.targetWeightTitle : s.servingsCountTitle),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            suffixText: isWeight ? s.gUnit : (s.isEn ? 'srv.' : 'порц.'),
            hintText: isWeight ? '1250' : '6',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(s.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(s.recalculate),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      final parsed = double.tryParse(ctrl.text.trim().replaceAll(',', '.'));
      if (parsed != null && parsed > 0) {
        setState(() {
          if (isWeight && baseYieldGrams > 0) {
            _scaleFactor = (parsed / baseYieldGrams).clamp(0.05, 50.0);
          } else if (!isWeight && recipe.servings > 0) {
            _scaleFactor = (parsed / recipe.servings).clamp(0.05, 50.0);
          }
        });
      }
    }
    ctrl.dispose();
  }

  Widget _buildIngredientsSection(
    BuildContext context,
    AppProvider provider,
    Recipe recipe,
    ChefSemanticColors sem,
    AppStrings s,
  ) {
    final cs = Theme.of(context).colorScheme;
    final hasAnyChecked = recipe.ingredients.any(
      (i) => provider.isIngredientChecked(recipe.id, i.id),
    );

    final activeUnitSystem =
        _unitSystemOverride ?? provider.settings.measurementSystem;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                s.ingredientsHeader(recipe.ingredients.length),
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            ActionChip(
              visualDensity: VisualDensity.compact,
              avatar: const Icon(Icons.straighten_rounded, size: 15),
              label: Text(
                activeUnitSystem.isImperial
                    ? s.unitsToggleImperial
                    : s.unitsToggleMetric,
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
              ),
              onPressed: () {
                HapticFeedback.selectionClick();
                setState(() {
                  _unitSystemOverride = activeUnitSystem.isImperial
                      ? MeasurementSystem.metric
                      : MeasurementSystem.imperial;
                });
              },
            ),
            if (hasAnyChecked) ...[
              const SizedBox(width: 4),
              TextButton(
                onPressed: () => provider.clearCheckedIngredients(recipe.id),
                child: Text(s.clearChecks),
              ),
            ],
          ],
        ),
        const SizedBox(height: 8),
        Card(
          clipBehavior: Clip.antiAlias,
          child: recipe.ingredients.isEmpty
              ? Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(s.noIngredientsYet),
                )
              : _buildIngredientsCardList(
                  context,
                  provider,
                  recipe,
                  activeUnitSystem,
                  cs,
                  sem,
                  s,
                ),
        ),
      ],
    );
  }

  Widget _buildIngredientsCardList(
    BuildContext context,
    AppProvider provider,
    Recipe recipe,
    MeasurementSystem activeUnitSystem,
    ColorScheme cs,
    ChefSemanticColors sem,
    AppStrings s,
  ) {
    final rows = <Widget>[];
    String? prevSection;

    for (var idx = 0; idx < recipe.ingredients.length; idx++) {
      final ing = recipe.ingredients[idx];
      final rawSec = ing.section?.trim();
      final sec = (rawSec == null || rawSec.isEmpty) ? null : rawSec;

      if (sec != null && sec != prevSection) {
        if (rows.isNotEmpty) {
          rows.add(const Divider(height: 1));
        }
        rows.add(
          _buildIngredientSectionHeader(
            context,
            provider,
            recipe,
            sec,
            cs,
            sem,
            s,
          ),
        );
      } else if (idx > 0) {
        rows.add(const Divider(height: 1));
      }
      prevSection = sec;

      rows.add(
        _buildIngredientRowTile(
          context,
          provider,
          recipe,
          ing,
          activeUnitSystem,
          cs,
          sem,
          s,
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: rows,
    );
  }

  Widget _buildIngredientSectionHeader(
    BuildContext context,
    AppProvider provider,
    Recipe recipe,
    String sectionName,
    ColorScheme cs,
    ChefSemanticColors sem,
    AppStrings s,
  ) {
    return Container(
      width: double.infinity,
      color: cs.surfaceContainerHighest.withValues(alpha: 0.55),
      padding: const EdgeInsets.fromLTRB(14, 7, 8, 7),
      child: Row(
        children: [
          Expanded(
            child: Text(
              sectionName,
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: cs.primary,
                    fontWeight: FontWeight.w700,
                  ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (provider.settings.isProMode) ...[
            const SizedBox(width: 6),
            TextButton.icon(
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              onPressed: () => _showExtractSectionToPrepDialog(
                context,
                provider,
                recipe,
                sectionName,
                s,
              ),
              icon: Icon(Icons.layers_outlined, size: 15, color: sem.prepBadge),
              label: Text(
                s.extractSectionToPrepBtn,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: sem.prepBadge,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildIngredientRowTile(
    BuildContext context,
    AppProvider provider,
    Recipe recipe,
    Ingredient ing,
    MeasurementSystem activeUnitSystem,
    ColorScheme cs,
    ChefSemanticColors sem,
    AppStrings s,
  ) {
    final checked = provider.isIngredientChecked(recipe.id, ing.id);
    final scaledAmount = ing.amount * _scaleFactor;
    final converted = UnitConverterService.convertIngredient(
      ingredient: ing,
      scaledAmount: scaledAmount,
      targetSystem: activeUnitSystem,
      localeCode: s.localeCode,
      nutritionService: provider.nutritionService,
    );
    final amountText = converted.displayAmount.isEmpty
        ? converted.unit
        : '${converted.displayAmount} ${converted.unit}'.trim();
    final subRecipe =
        ing.isSubRecipe ? provider.getRecipeById(ing.subRecipeId!) : null;

    return Container(
      decoration: ing.isSubRecipe
          ? BoxDecoration(
              border: Border(
                left: BorderSide(
                  color: sem.prepBadge,
                  width: 3.5,
                ),
              ),
            )
          : null,
      child: InkWell(
        onTap: () => provider.toggleIngredientChecked(recipe.id, ing.id),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 10,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              SizedBox(
                width: 32,
                height: 32,
                child: Checkbox(
                  value: checked,
                  onChanged: (_) =>
                      provider.toggleIngredientChecked(recipe.id, ing.id),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Opacity(
                  opacity: checked ? 0.48 : 1.0,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            ing.name,
                            style: Theme.of(context)
                                .textTheme
                                .bodyMedium
                                ?.copyWith(
                                  fontWeight: FontWeight.w500,
                                  decoration: checked
                                      ? TextDecoration.lineThrough
                                      : null,
                                ),
                          ),
                          if (subRecipe != null)
                            InkWell(
                              onTap: () {
                                final requiredGrams = provider.nutritionService
                                        .estimateIngredientGrams(
                                          ing,
                                          provider.recipesById,
                                        ) *
                                    _scaleFactor;
                                Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => RecipeDetailScreen(
                                      recipeId: subRecipe.id,
                                      initialTargetWeightGrams:
                                          requiredGrams > 0
                                              ? requiredGrams
                                              : null,
                                    ),
                                  ),
                                );
                              },
                              borderRadius:
                                  BorderRadius.circular(ChefTokens.radiusXs),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 2.5,
                                ),
                                decoration: BoxDecoration(
                                  color: sem.prepBadgeBg,
                                  borderRadius: BorderRadius.circular(
                                    ChefTokens.radiusXs,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      s.prepBadge,
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                        color: sem.prepBadge,
                                      ),
                                    ),
                                    const SizedBox(width: 3),
                                    Icon(
                                      Icons.open_in_new_rounded,
                                      size: 11,
                                      color: sem.prepBadge,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                      if (subRecipe != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(
                            s.subRecipeTapHint(
                              ChefFormatters.ingredientsCount(
                                subRecipe.ingredients.length,
                                localeCode: s.localeCode,
                              ),
                              amountText,
                            ),
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(color: sem.prepBadge),
                          ),
                        )
                      else if (ing.note != null && ing.note!.trim().isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(
                            ing.note!,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Opacity(
                opacity: checked ? 0.48 : 1.0,
                child: Text(
                  amountText,
                  style: ChefTextStyles.ingredientQty(
                    context,
                    color: ing.isSubRecipe ? sem.prepBadge : cs.onSurface,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showExtractSectionToPrepDialog(
    BuildContext context,
    AppProvider provider,
    Recipe recipe,
    String sectionName,
    AppStrings s,
  ) async {
    final targetNorm = sectionName.trim().toLowerCase();
    final sectionIngredients = recipe.ingredients
        .where((i) => (i.section?.trim().toLowerCase() ?? '') == targetNorm)
        .toList();
    if (sectionIngredients.isEmpty) return;

    final matchingSteps = recipe.steps
        .where((st) => (st.section?.trim().toLowerCase() ?? '') == targetNorm)
        .toList();

    double estGrams = 0;
    for (final ing in sectionIngredients) {
      estGrams += provider.nutritionService.estimateIngredientGrams(
        ing,
        provider.recipesById,
      );
    }
    final defaultWeight = estGrams > 0 ? estGrams.roundToDouble() : 100.0;

    final cleanedSection = sectionName
        .replaceFirst(RegExp(r'^(?:для|на|for)\s+', caseSensitive: false), '')
        .trim();
    final displaySection = cleanedSection.isNotEmpty
        ? cleanedSection[0].toUpperCase() + cleanedSection.substring(1)
        : sectionName;
    final defaultTitle = '$displaySection — ${recipe.title}';

    final summaryText =
        '${ChefFormatters.ingredientsCount(sectionIngredients.length, localeCode: s.localeCode)} · '
        '~${ChefFormatters.formatWeightCompact(defaultWeight, localeCode: s.localeCode)}';

    final dialogRes = await showDialog<_ExtractSectionDialogResult>(
      context: context,
      builder: (_) => _ExtractSectionDialog(
        initialTitle: defaultTitle,
        summaryText: summaryText,
        strings: s,
      ),
    );

    if (dialogRes == null || dialogRes.title.isEmpty || !context.mounted) return;
    final prepTitle = dialogRes.title;
    final replaceInParent = dialogRes.replaceInParent;

    const uuid = Uuid();
    final now = DateTime.now().toUtc();
    final newPrepId = uuid.v4();
    final newPrep = Recipe(
      id: newPrepId,
      title: prepTitle,
      description: recipe.title,
      bookId: recipe.effectiveBookId,
      categoryIds: const ['cat_prep'],
      placeholderColorIndex: prepTitle.hashCode.abs() % 6,
      servings: recipe.servings,
      targetYieldGrams: estGrams > 0 ? defaultWeight : null,
      isPrep: true,
      isImported: recipe.isImported,
      ingredients: sectionIngredients
          .map((i) => i.copyWith(clearSection: true))
          .toList(),
      steps: [
        for (var i = 0; i < matchingSteps.length; i++)
          matchingSteps[i].copyWith(order: i + 1, clearSection: true),
      ],
      createdAt: now,
      updatedAt: now,
    );

    await provider.saveRecipe(newPrep);

    if (replaceInParent) {
      final nextIngredients = <Ingredient>[];
      var inserted = false;
      for (final ing in recipe.ingredients) {
        if ((ing.section?.trim().toLowerCase() ?? '') == targetNorm) {
          if (!inserted) {
            nextIngredients.add(
              Ingredient(
                id: uuid.v4(),
                name: prepTitle,
                amount: defaultWeight,
                unit: UnitConverterService.defaultUnitForLocale(s.localeCode),
                subRecipeId: newPrepId,
              ),
            );
            inserted = true;
          }
        } else {
          nextIngredients.add(ing);
        }
      }
      await provider.saveRecipe(
        recipe.copyWith(ingredients: nextIngredients, updatedAt: now),
      );
    }

    if (!context.mounted) return;
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        persist: false,
        duration: const Duration(seconds: 4),
        content: Text(s.sectionExtractedSnack(prepTitle)),
        action: SnackBarAction(
          label: s.open,
          onPressed: () {
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => RecipeDetailScreen(recipeId: newPrepId),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildStepsSection(
    BuildContext context,
    AppProvider provider,
    Recipe recipe,
    ChefSemanticColors sem,
    AppStrings s,
  ) {
    final cs = Theme.of(context).colorScheme;
    final stepWidgets = <Widget>[];
    String? prevStepSection;
    for (var i = 0; i < recipe.steps.length; i++) {
      final step = recipe.steps[i];
      final rawSec = step.section?.trim();
      final sec = (rawSec == null || rawSec.isEmpty) ? null : rawSec;
      if (sec != null && sec != prevStepSection) {
        stepWidgets.add(
          Padding(
            padding: EdgeInsets.only(top: i == 0 ? 0 : 6, bottom: 8),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: cs.surfaceContainerHighest.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(ChefTokens.radiusXs),
              ),
              child: Text(
                sec,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: cs.primary,
                      fontWeight: FontWeight.w700,
                    ),
              ),
            ),
          ),
        );
      }
      prevStepSection = sec;
      stepWidgets.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: _buildStepCard(
            context,
            provider,
            recipe,
            step,
            i + 1,
            cs,
            sem,
            s,
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          s.stepsHeader(
            ChefFormatters.stepsCount(
              recipe.steps.length,
              localeCode: s.localeCode,
            ),
          ),
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 10),
        if (recipe.steps.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(s.noStepsYet),
            ),
          )
        else
          ...stepWidgets,
      ],
    );
  }

  Widget _buildStepCard(
    BuildContext context,
    AppProvider provider,
    Recipe recipe,
    RecipeStep step,
    int indexNumber,
    ColorScheme cs,
    ChefSemanticColors sem,
    AppStrings s,
  ) {
    final completed = provider.isStepCompleted(recipe.id, step.id);
    final stepTitle = s.stepLabel(indexNumber);

    return Card(
      child: InkWell(
        onTap: () => provider.toggleStepCompleted(recipe.id, step.id),
        borderRadius: BorderRadius.circular(ChefTokens.radiusCard),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: completed ? cs.secondary : cs.primaryContainer,
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: completed
                      ? Icon(Icons.check_rounded,
                          size: 18, color: cs.onSecondary)
                      : Text(
                          '$indexNumber',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: cs.onPrimaryContainer,
                            fontFeatures: ChefTextStyles.tabular,
                          ),
                        ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Opacity(
                      opacity: completed ? 0.55 : 1.0,
                      child: Text(
                        UnitConverterService.convertStepTemperatures(
                          step.instruction,
                          _unitSystemOverride ??
                              context
                                  .read<AppProvider>()
                                  .settings
                                  .measurementSystem,
                        ),
                        style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                              fontSize: _cookMode ? 18 : 16,
                              decoration: completed
                                  ? TextDecoration.lineThrough
                                  : null,
                            ),
                      ),
                    ),
                    if (step.tip != null && step.tip!.trim().isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: cs.surfaceContainer,
                          borderRadius:
                              BorderRadius.circular(ChefTokens.radiusSm),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              Icons.tips_and_updates_outlined,
                              size: 16,
                              color: cs.primary,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                step.tip!,
                                style: Theme.of(context)
                                    .textTheme
                                    .bodySmall
                                    ?.copyWith(
                                      color: cs.onSurface,
                                    ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    if (step.hasTimer) ...[
                      const SizedBox(height: 10),
                      // Изолированный Selector<TimerProvider>: 1-сек тики перерисовывают ТОЛЬКО эту кнопку!
                      Selector<TimerProvider, KitchenTimer?>(
                        selector: (_, tp) => tp.findStepTimer(
                          recipe.id,
                          stepTitle,
                        ),
                        builder: (context, activeStepTimer, _) {
                          return SizedBox(
                            height: 44,
                            child: FilledButton.tonalIcon(
                              onPressed: () {
                                final tp = context.read<TimerProvider>();
                                if (activeStepTimer != null) {
                                  tp.toggleTimerPause(activeStepTimer.id);
                                } else {
                                  tp.startTimer(
                                    label: stepTitle,
                                    durationSeconds: step.timerSeconds!,
                                    recipeId: recipe.id,
                                    recipeTitle: recipe.title,
                                  );
                                }
                              },
                              icon: Icon(
                                activeStepTimer == null
                                    ? Icons.timer_outlined
                                    : (activeStepTimer.isRunning
                                        ? Icons.pause_rounded
                                        : Icons.play_arrow_rounded),
                                size: 18,
                                color: activeStepTimer != null
                                    ? sem.timerRunning
                                    : cs.primary,
                              ),
                              label: Text(
                                activeStepTimer == null
                                    ? s.startTimerBtn(
                                        ChefFormatters.formatTimerSeconds(
                                          step.timerSeconds!,
                                        ),
                                      )
                                    : (activeStepTimer.isFinished
                                        ? s.timerDoneRepeat
                                        : s.runningTimerBtn(
                                            ChefFormatters.formatTimerSeconds(
                                              activeStepTimer.remainingSeconds,
                                            ),
                                            activeStepTimer.isRunning,
                                          )),
                                style: const TextStyle(
                                  fontFeatures: ChefTextStyles.tabular,
                                ),
                              ),
                            ),
                          );
                        },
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

  Future<void> _showAddToShoppingSheet(
    BuildContext context,
    AppProvider provider,
    Recipe recipe,
    AppStrings s,
  ) async {
    final selectedIds = {for (final i in recipe.ingredients) i.id};
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    s.addToShoppingTitle,
                    style: Theme.of(ctx).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    s.addToShoppingSubtitle(
                      ChefFormatters.formatNumber(_scaleFactor),
                    ),
                    style: Theme.of(ctx).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 12),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 320),
                    child: Builder(
                      builder: (ctx) {
                        final tiles = <Widget>[];
                        String? prevSec;
                        for (final ing in recipe.ingredients) {
                          final rawSec = ing.section?.trim();
                          final sec = (rawSec == null || rawSec.isEmpty)
                              ? null
                              : rawSec;
                          if (sec != null && sec != prevSec) {
                            tiles.add(
                              Padding(
                                padding: EdgeInsets.only(
                                  top: tiles.isEmpty ? 0 : 8,
                                  bottom: 2,
                                ),
                                child: Text(
                                  sec,
                                  style: Theme.of(ctx)
                                      .textTheme
                                      .labelMedium
                                      ?.copyWith(
                                        color: Theme.of(ctx)
                                            .colorScheme
                                            .primary,
                                        fontWeight: FontWeight.w700,
                                      ),
                                ),
                              ),
                            );
                          }
                          prevSec = sec;
                          tiles.add(
                            CheckboxListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              value: selectedIds.contains(ing.id),
                              title: Text(ing.name),
                              secondary: Text(
                                ChefFormatters.formatAmount(
                                  ing.amount * _scaleFactor,
                                  ing.unit,
                                  localeCode: s.localeCode,
                                ),
                                style: ChefTextStyles.ingredientQty(ctx),
                              ),
                              onChanged: (v) {
                                setSheetState(() {
                                  if (v == true) {
                                    selectedIds.add(ing.id);
                                  } else {
                                    selectedIds.remove(ing.id);
                                  }
                                });
                              },
                            ),
                          );
                        }
                        return ListView(
                          shrinkWrap: true,
                          children: tiles,
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: FilledButton.icon(
                      onPressed: selectedIds.isEmpty
                          ? null
                          : () async {
                              final chosen = recipe.ingredients
                                  .where((i) => selectedIds.contains(i.id))
                                  .toList();
                              final count = await provider
                                  .addIngredientsToShoppingList(
                                recipe: recipe,
                                ingredients: chosen,
                                scaleFactor: _scaleFactor,
                              );
                              if (!ctx.mounted) return;
                              Navigator.pop(ctx);
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(s.addedToShoppingMsg(count)),
                                ),
                              );
                            },
                      icon: const Icon(Icons.shopping_cart_checkout_rounded),
                      label: Text('${s.add} (${selectedIds.length})'),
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

  Future<void> _showAddToCalendarDialog(
    BuildContext context,
    AppProvider provider,
    Recipe recipe,
    int defaultServings,
    AppStrings s,
  ) async {
    var selectedDate = DateTime.now();
    var mealType = recipe.isPrep ? MealType.prep : MealType.dinner;
    final noteCtrl = TextEditingController();

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          title: Text(s.scheduleInCalendar),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.calendar_today_rounded),
                title: Text(
                  ChefFormatters.formatShortDate(
                    selectedDate,
                    localeCode: s.localeCode,
                  ),
                ),
                trailing: Text(s.edit),
                onTap: () async {
                  final picked = await showDatePicker(
                    context: ctx,
                    initialDate: selectedDate,
                    firstDate: DateTime.now().subtract(const Duration(days: 30)),
                    lastDate: DateTime.now().add(const Duration(days: 365)),
                  );
                  if (picked != null) {
                    setDlgState(() => selectedDate = picked);
                  }
                },
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final mt in MealType.values)
                    ChoiceChip(
                      label: Text(s.mealTypeLabel(mt)),
                      selected: mealType == mt,
                      onSelected: (_) => setDlgState(() => mealType = mt),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: noteCtrl,
                decoration: InputDecoration(
                  labelText: s.optionalComment,
                  hintText: s.optionalCommentHint,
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
              child: Text(s.add),
            ),
          ],
        ),
      ),
    );

    if (saved == true) {
      await provider.addMealPlanEntry(
        MealPlanEntry(
          id: _uuid.v4(),
          date: DateTime(selectedDate.year, selectedDate.month, selectedDate.day),
          mealType: mealType,
          recipeId: recipe.id,
          servings: defaultServings,
          note: noteCtrl.text.trim().isEmpty ? null : noteCtrl.text.trim(),
        ),
      );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(s.scheduledMsg(recipe.title, s.mealTypeLabel(mealType))),
          ),
        );
      }
    }
    noteCtrl.dispose();
  }

  Future<void> _showResolveNutritionSheet(
    BuildContext context,
    AppProvider provider,
    List<String> unmatchedNames,
    AppStrings s,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                s.resolveNutritionTitle,
                style: Theme.of(ctx).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              if (provider.settings.hasEffectiveAiAccess) ...[
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: () async {
                      Navigator.pop(ctx);
                      final count = await provider.lookupMissingNutritionWithAi(
                        unmatchedNames,
                      );
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            count > 0
                                ? s.aiNutritionUpdated(count)
                                : s.aiNutritionFailed,
                          ),
                        ),
                      );
                    },
                    icon: const Icon(Icons.auto_awesome_rounded),
                    label: Text(
                      provider.settings.isUsingTrialAiCredits
                          ? (s.isEn
                              ? 'Calculate via ChefBook AI (${provider.settings.freeAiCreditsRemaining}/${AppSettings.defaultFreeAiCredits})'
                              : 'Рассчитать через ИИ ChefBook (${provider.settings.freeAiCreditsRemaining}/${AppSettings.defaultFreeAiCredits})')
                          : s.calcViaAi(provider.settings.aiProvider.label),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],
              for (final name in unmatchedNames)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(name),
                  subtitle: Text(s.tapToSetPer100g),
                  trailing: const Icon(Icons.edit_outlined),
                  onTap: () async {
                    Navigator.pop(ctx);
                    await _promptCustomIngredientNutrition(
                      context,
                      provider,
                      name,
                      s,
                    );
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _promptCustomIngredientNutrition(
    BuildContext context,
    AppProvider provider,
    String ingredientName,
    AppStrings s,
  ) async {
    final kcalCtrl = TextEditingController();
    final pCtrl = TextEditingController();
    final fCtrl = TextEditingController();
    final cCtrl = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${s.per100g}: $ingredientName'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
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
            child: Text(s.saveToDb),
          ),
        ],
      ),
    );

    if (ok == true) {
      double p(TextEditingController c) =>
          double.tryParse(c.text.trim().replaceAll(',', '.')) ?? 0;
      await provider.saveCustomNutritionEntry(
        ingredientName,
        NutritionInfo(
          calories: p(kcalCtrl),
          protein: p(pCtrl),
          fat: p(fCtrl),
          carbs: p(cCtrl),
        ),
      );
    }
    kcalCtrl.dispose();
    pCtrl.dispose();
    fCtrl.dispose();
    cCtrl.dispose();
  }

  Future<void> _showManualNutritionDialog(
    BuildContext context,
    AppProvider provider,
    Recipe recipe,
    NutritionInfo currentPer100g,
    AppStrings s,
  ) async {
    final kcalCtrl = TextEditingController(
      text: currentPer100g.calories.round().toString(),
    );
    final pCtrl = TextEditingController(
      text: ChefFormatters.formatNumber(currentPer100g.protein),
    );
    final fCtrl = TextEditingController(
      text: ChefFormatters.formatNumber(currentPer100g.fat),
    );
    final cCtrl = TextEditingController(
      text: ChefFormatters.formatNumber(currentPer100g.carbs),
    );

    final action = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.manualMacrosPer100g),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: kcalCtrl,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(labelText: '${s.kcalLabel} / 100${s.gUnit}'),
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
          if (recipe.manualNutritionOverride != null)
            TextButton(
              onPressed: () => Navigator.pop(ctx, 'clear'),
              child: Text(s.autoCalc),
            ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'cancel'),
            child: Text(s.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, 'save'),
            child: Text(s.save),
          ),
        ],
      ),
    );

    if (action == 'clear') {
      await provider.saveRecipe(recipe.copyWith(clearManualNutrition: true));
    } else if (action == 'save') {
      double p(TextEditingController c) =>
          double.tryParse(c.text.trim().replaceAll(',', '.')) ?? 0;
      await provider.saveRecipe(
        recipe.copyWith(
          manualNutritionOverride: NutritionInfo(
            calories: p(kcalCtrl),
            protein: p(pCtrl),
            fat: p(fCtrl),
            carbs: p(cCtrl),
          ),
        ),
      );
    }
    kcalCtrl.dispose();
    pCtrl.dispose();
    fCtrl.dispose();
    cCtrl.dispose();
  }

  /// Структурированный формат рецепта для Telegram / WhatsApp / Instagram
  static String formatRecipeShareText(
    Recipe recipe,
    NutritionCalculationResult nutrition,
    AppStrings s, {
    double scaleFactor = 1.0,
  }) {
    final timeStr = ChefFormatters.formatDurationMinutes(
      recipe.totalTimeMinutes,
      localeCode: s.localeCode,
    );
    final metaParts = <String>[
      if (timeStr.isNotEmpty) '⏱ $timeStr',
      '🍽 ${ChefFormatters.servingsShort(recipe.servings * scaleFactor, localeCode: s.localeCode)}',
      if (nutrition.effectiveYieldGrams > 0)
        '⚖ ${ChefFormatters.formatWeightCompact(nutrition.effectiveYieldGrams * scaleFactor, localeCode: s.localeCode)}',
    ];

    final buf = StringBuffer()
      ..writeln(
        '🍳 ${recipe.title}${recipe.isPrep ? ' [${s.prepBadge}]' : ''}',
      )
      ..writeln(metaParts.join(' · '));

    if (!nutrition.perServing.isEmpty) {
      buf.writeln(
        '🔥 ${nutrition.perServing.calories.round()} ${s.kcalUnit} '
        '(${s.pShort} ${ChefFormatters.formatNumber(nutrition.perServing.protein)} / '
        '${s.fShort} ${ChefFormatters.formatNumber(nutrition.perServing.fat)} / '
        '${s.cShort} ${ChefFormatters.formatNumber(nutrition.perServing.carbs)})',
      );
    }

    buf
      ..writeln()
      ..writeln('${s.ingredientsHeader(recipe.ingredients.length)}:');
    String? prevIngSec;
    for (final ing in recipe.ingredients) {
      final sec = ing.section?.trim();
      if (sec != null && sec.isNotEmpty && sec != prevIngSec) {
        buf.writeln('[$sec]');
      }
      prevIngSec = (sec != null && sec.isNotEmpty) ? sec : null;
      buf.writeln(
        '• ${ing.name} — ${ChefFormatters.formatAmount(ing.amount * scaleFactor, ing.unit, localeCode: s.localeCode)}'
        '${ing.note != null ? ' (${ing.note})' : ''}',
      );
    }

    if (recipe.steps.isNotEmpty) {
      buf
        ..writeln()
        ..writeln('${s.isEn ? 'PREPARATION' : 'ПРИГОТОВЛЕНИЕ'}:');
      String? prevStepSec;
      for (var i = 0; i < recipe.steps.length; i++) {
        final step = recipe.steps[i];
        final sec = step.section?.trim();
        if (sec != null && sec.isNotEmpty && sec != prevStepSec) {
          buf.writeln('[$sec]');
        }
        prevStepSec = (sec != null && sec.isNotEmpty) ? sec : null;
        buf.writeln('${i + 1}. ${step.instruction}');
      }
    }

    buf
      ..writeln()
      ..write('— ChefBook');
    return buf.toString();
  }

  Future<void> _translateCurrentRecipe(
    BuildContext context,
    AppProvider provider,
    Recipe recipe,
    AppStrings s,
  ) async {
    if (_isTranslating) return;
    setState(() => _isTranslating = true);
    try {
      final res = await provider.translateRecipeToAppLanguage(
        recipe,
        saveToBook: true,
      );
      if (!context.mounted) return;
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
    } finally {
      if (mounted) setState(() => _isTranslating = false);
    }
  }

  Future<void> _shareChefCard(
    BuildContext context,
    AppProvider provider,
    Recipe recipe,
    AppStrings s,
  ) async {
    try {
      final card = await provider.buildRecipeCardPayload(recipe);
      final safeName = recipe.title
          .trim()
          .replaceAll(RegExp(r'[^\wа-яА-ЯёЁ\- ]+'), '')
          .replaceAll(RegExp(r'\s+'), '_');
      final filename =
          '${safeName.isEmpty ? 'recipe' : safeName}_ChefBook.chefcard';
      await exportJsonFile(
        filename: filename,
        jsonContent: card.toPrettyJson(),
        shareText: s.chefCardShareCaption(recipe.title, card.displayChefName),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${s.isEn ? 'Share error' : 'Ошибка отправки'}: $e')),
      );
    }
  }

  Future<void> _shareRecipeText(
    Recipe recipe,
    NutritionCalculationResult nutrition,
    AppStrings s,
  ) async {
    final text = formatRecipeShareText(
      recipe,
      nutrition,
      s,
      scaleFactor: _scaleFactor,
    );
    try {
      await SharePlus.instance.share(
        ShareParams(text: text, subject: recipe.title),
      );
    } catch (_) {
      await Clipboard.setData(ClipboardData(text: text));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(s.recipeCopiedToClipboard)),
        );
      }
    }
  }

  void _openEditor(BuildContext context, Recipe recipe) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => RecipeEditorScreen(initialRecipe: recipe),
      ),
    );
  }

  Future<bool?> _confirmDelete(
    BuildContext context,
    String title,
    AppStrings s,
  ) {
    return showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.deleteConfirmTitle),
        content: Text(s.deleteConfirmBody(title)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(s.cancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(s.delete),
          ),
        ],
      ),
    );
  }
}

class _OverlayCircleButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final Color? accentColor;
  final VoidCallback onPressed;

  const _OverlayCircleButton({
    required this.icon,
    required this.tooltip,
    this.accentColor,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(6),
      child: Tooltip(
        message: tooltip,
        child: Material(
          color: ChefPalette.photoPillScrim,
          shape: const CircleBorder(),
          child: InkWell(
            onTap: onPressed,
            customBorder: const CircleBorder(),
            child: SizedBox(
              width: 38,
              height: 38,
              child: Icon(icon, size: 20, color: accentColor ?? Colors.white),
            ),
          ),
        ),
      ),
    );
  }
}

class _HeroPill extends StatelessWidget {
  final IconData icon;
  final String label;

  const _HeroPill({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: ChefPalette.photoPillScrim,
        borderRadius: BorderRadius.circular(ChefTokens.radiusPill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: Colors.white),
          const SizedBox(width: 4),
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: Colors.white,
              fontFeatures: ChefTextStyles.tabular,
            ),
          ),
        ],
      ),
    );
  }
}

class _ExtractSectionDialogResult {
  final String title;
  final bool replaceInParent;

  const _ExtractSectionDialogResult({
    required this.title,
    required this.replaceInParent,
  });
}

class _ExtractSectionDialog extends StatefulWidget {
  final String initialTitle;
  final String summaryText;
  final AppStrings strings;

  const _ExtractSectionDialog({
    required this.initialTitle,
    required this.summaryText,
    required this.strings,
  });

  @override
  State<_ExtractSectionDialog> createState() => _ExtractSectionDialogState();
}

class _ExtractSectionDialogState extends State<_ExtractSectionDialog> {
  late final TextEditingController _titleCtrl;
  bool _replaceInParent = true;

  @override
  void initState() {
    super.initState();
    _titleCtrl = TextEditingController(text: widget.initialTitle);
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.strings;
    return AlertDialog(
      title: Text(s.extractSectionDialogTitle),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.summaryText,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _titleCtrl,
              autofocus: true,
              decoration: InputDecoration(
                labelText: s.recipeNameRequired,
              ),
            ),
            const SizedBox(height: 8),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: _replaceInParent,
              title: Text(
                s.replaceSectionWithPrepLabel,
                style: Theme.of(context).textTheme.bodySmall,
              ),
              onChanged: (v) =>
                  setState(() => _replaceInParent = v ?? true),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(s.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(
            context,
            _ExtractSectionDialogResult(
              title: _titleCtrl.text.trim(),
              replaceInParent: _replaceInParent,
            ),
          ),
          child: Text(s.create),
        ),
      ],
    );
  }
}
