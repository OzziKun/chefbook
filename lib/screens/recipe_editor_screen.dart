import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../l10n/app_strings.dart';
import '../models/ingredient.dart';
import '../models/nutrition_info.dart';
import '../models/recipe.dart';
import '../models/recipe_book.dart';
import '../models/recipe_step.dart';
import '../providers/app_provider.dart';
import '../services/ingredient_parser.dart';
import '../services/unit_converter_service.dart';
import '../theme/chef_theme.dart';
import '../utils/formatters.dart';
import '../widgets/recipe_cover.dart';

/// Полный редактор техкарты рецепта / ЗАГОТОВКИ
class RecipeEditorScreen extends StatefulWidget {
  final Recipe? initialRecipe;
  final bool startAsPrep;

  const RecipeEditorScreen({
    super.key,
    this.initialRecipe,
    this.startAsPrep = false,
  });

  @override
  State<RecipeEditorScreen> createState() => _RecipeEditorScreenState();
}

class _RecipeEditorScreenState extends State<RecipeEditorScreen> {
  static const _uuid = Uuid();

  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleCtrl;
  late final TextEditingController _descCtrl;
  late final TextEditingController _prepMinCtrl;
  late final TextEditingController _cookMinCtrl;
  late final TextEditingController _servingsCtrl;
  late final TextEditingController _yieldCtrl;
  late final TextEditingController _sourceUrlCtrl;

  bool _useManualNutrition = false;
  late final TextEditingController _manKcalCtrl;
  late final TextEditingController _manProtCtrl;
  late final TextEditingController _manFatCtrl;
  late final TextEditingController _manCarbsCtrl;

  late bool _isPrep;
  late int _colorIndex;
  String? _photoUrl;
  String? _photoBase64;
  late Set<String> _categoryIds;
  late Set<String> _tagIds;
  late String _bookId;

  final List<_EditableIngredient> _ingredients = [];
  final List<_EditableStep> _steps = [];

  @override
  void initState() {
    super.initState();
    final r = widget.initialRecipe;
    _titleCtrl = TextEditingController(text: r?.title ?? '');
    _descCtrl = TextEditingController(text: r?.description ?? '');
    _prepMinCtrl = TextEditingController(
      text: (r?.prepTimeMinutes ?? 10).toString(),
    );
    _cookMinCtrl = TextEditingController(
      text: (r?.cookTimeMinutes ?? 20).toString(),
    );
    _servingsCtrl = TextEditingController(text: (r?.servings ?? 4).toString());
    _yieldCtrl = TextEditingController(
      text: r?.targetYieldGrams != null
          ? r!.targetYieldGrams!.round().toString()
          : '',
    );
    _sourceUrlCtrl = TextEditingController(text: r?.sourceUrl ?? '');

    _isPrep = r?.isPrep ?? widget.startAsPrep;
    _colorIndex = r?.placeholderColorIndex ?? 0;
    _photoUrl = r?.photoUrl;
    _photoBase64 = r?.photoBase64;
    _categoryIds = Set<String>.from(
      r?.categoryIds ?? (widget.startAsPrep ? ['cat_prep'] : ['cat_mains']),
    );
    _tagIds = Set<String>.from(r?.tagIds ?? const []);
    _bookId = r?.effectiveBookId ??
        context.read<AppProvider>().selectedBookId ??
        RecipeBook.personalId;

    _useManualNutrition = r?.manualNutritionOverride != null;
    final mn = r?.manualNutritionOverride ?? NutritionInfo.zero;
    _manKcalCtrl = TextEditingController(
      text: _useManualNutrition ? mn.calories.round().toString() : '',
    );
    _manProtCtrl = TextEditingController(
      text: _useManualNutrition ? ChefFormatters.formatNumber(mn.protein) : '',
    );
    _manFatCtrl = TextEditingController(
      text: _useManualNutrition ? ChefFormatters.formatNumber(mn.fat) : '',
    );
    _manCarbsCtrl = TextEditingController(
      text: _useManualNutrition ? ChefFormatters.formatNumber(mn.carbs) : '',
    );

    if (r != null && r.ingredients.isNotEmpty) {
      for (final ing in r.ingredients) {
        _ingredients.add(_EditableIngredient.fromModel(ing));
      }
    } else {
      final localeCode = context.read<AppProvider>().settings.localeCode;
      _ingredients.add(
        _EditableIngredient.empty(
          defaultUnit: UnitConverterService.defaultUnitForLocale(localeCode),
        ),
      );
    }

    if (r != null && r.steps.isNotEmpty) {
      for (final st in r.steps) {
        _steps.add(_EditableStep.fromModel(st));
      }
    } else {
      _steps.add(_EditableStep.empty());
    }
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descCtrl.dispose();
    _prepMinCtrl.dispose();
    _cookMinCtrl.dispose();
    _servingsCtrl.dispose();
    _yieldCtrl.dispose();
    _sourceUrlCtrl.dispose();
    _manKcalCtrl.dispose();
    _manProtCtrl.dispose();
    _manFatCtrl.dispose();
    _manCarbsCtrl.dispose();
    for (final i in _ingredients) {
      i.dispose();
    }
    for (final s in _steps) {
      s.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final s = AppStrings.forCode(provider.settings.localeCode);
    final cs = Theme.of(context).colorScheme;
    final sem = ChefSemanticColors.of(context);
    final isEditing = widget.initialRecipe != null &&
        provider.getRecipeById(widget.initialRecipe!.id) != null;

    final previewRecipe = Recipe(
      id: widget.initialRecipe?.id ?? 'preview',
      title: _titleCtrl.text,
      photoUrl: _photoUrl,
      photoBase64: _photoBase64,
      placeholderColorIndex: _colorIndex,
      isPrep: _isPrep,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(isEditing ? s.editRecipeTitle : s.newRecipeTitle),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton.icon(
              onPressed: () => _save(provider),
              icon: const Icon(Icons.check_rounded, size: 18),
              label: Text(s.save),
            ),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 820),
          child: Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 80),
              children: [
                // Блок обложки: фото / URL / 6 градиентов
                Card(
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: [
                      SizedBox(
                        height: 172,
                        width: double.infinity,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            RecipeCover(
                              recipe: previewRecipe,
                              iconSize: 52,
                              cacheWidth: 800,
                            ),
                            if (_photoBase64 != null || _photoUrl != null)
                              Positioned(
                                top: 8,
                                right: 8,
                                child: FilledButton.tonalIcon(
                                  onPressed: () => setState(() {
                                    _photoBase64 = null;
                                    _photoUrl = null;
                                  }),
                                  icon: const Icon(Icons.close_rounded, size: 16),
                                  label: Text(s.removePhoto),
                                ),
                              ),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          children: [
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                FilledButton.tonalIcon(
                                  onPressed: () =>
                                      _pickPhoto(ImageSource.gallery, s),
                                  icon: const Icon(Icons.photo_library_outlined,
                                      size: 18),
                                  label: Text(s.galleryFile),
                                ),
                                if (!kIsWeb)
                                  FilledButton.tonalIcon(
                                    onPressed: () =>
                                        _pickPhoto(ImageSource.camera, s),
                                    icon: const Icon(Icons.camera_alt_outlined,
                                        size: 18),
                                    label: Text(s.camera),
                                  ),
                                OutlinedButton.icon(
                                  onPressed: () => _promptPhotoUrl(s),
                                  icon: const Icon(Icons.link_rounded, size: 18),
                                  label: Text(s.photoUrlBtn),
                                ),
                                OutlinedButton.icon(
                                  onPressed: () => _pickChefLabelCover(s),
                                  icon: const Icon(Icons.liquor_rounded, size: 18),
                                  label: Text(s.chefLabelCoverBtn),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Wrap(
                              alignment: WrapAlignment.center,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                Text(
                                  s.placeholderColor,
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                                for (var i = 0;
                                    i < ChefCardGradients.presets.length;
                                    i++)
                                  GestureDetector(
                                    onTap: () =>
                                        setState(() => _colorIndex = i),
                                    child: Container(
                                      width: 26,
                                      height: 26,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        gradient: ChefCardGradients.byIndex(i),
                                        border: Border.all(
                                          color: _colorIndex == i
                                              ? cs.onSurface
                                              : Colors.transparent,
                                          width: 2.5,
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

                const SizedBox(height: 14),

                TextFormField(
                  controller: _titleCtrl,
                  decoration: InputDecoration(
                    labelText: s.recipeNameRequired,
                    hintText: s.recipeNameHint,
                  ),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? s.enterRecipeName : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _descCtrl,
                  minLines: 2,
                  maxLines: 4,
                  decoration: InputDecoration(
                    labelText: s.descriptionLabel,
                    hintText: s.descriptionHint,
                  ),
                ),

                const SizedBox(height: 12),

                Card(
                  color: _isPrep ? sem.prepBadgeBg : cs.surfaceContainerLow,
                  child: SwitchListTile(
                    title: Text(
                      s.isPrepSwitchTitle,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            color: _isPrep ? sem.prepBadge : cs.onSurface,
                          ),
                    ),
                    subtitle: Text(s.isPrepSwitchSubtitle),
                    secondary: Icon(
                      Icons.layers_rounded,
                      color: _isPrep ? sem.prepBadge : cs.onSurfaceVariant,
                    ),
                    value: _isPrep,
                    onChanged: (v) {
                      setState(() {
                        _isPrep = v;
                        if (v) _categoryIds.add('cat_prep');
                      });
                    },
                  ),
                ),

                const SizedBox(height: 14),

                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _prepMinCtrl,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          labelText: s.prepTimeLabel,
                          suffixText: s.isEn ? 'm' : 'мин',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextFormField(
                        controller: _cookMinCtrl,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          labelText: s.cookTimeLabel,
                          suffixText: s.isEn ? 'm' : 'мин',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextFormField(
                        controller: _servingsCtrl,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          labelText: s.servingsFieldLabel,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextFormField(
                        controller: _yieldCtrl,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          labelText: s.yieldFieldLabel,
                          suffixText: s.gUnit,
                          hintText: s.autoHint,
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 16),

                if (provider.books.length > 1) ...[
                  Text(s.recipeBookFieldLabel,
                      style: Theme.of(context).textTheme.titleSmall),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      for (final b in provider.books)
                        ChoiceChip(
                          label: Text(provider.bookDisplayName(b)),
                          selected: _bookId == b.id,
                          onSelected: (_) => setState(() => _bookId = b.id),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                ],

                Text(s.categoriesLabel,
                    style: Theme.of(context).textTheme.titleSmall),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    for (final cat in provider.categories)
                      FilterChip(
                        label: Text(s.categoryName(cat.id, cat.name)),
                        selected: _categoryIds.contains(cat.id),
                        onSelected: (sel) {
                          setState(() {
                            if (sel) {
                              _categoryIds.add(cat.id);
                            } else {
                              _categoryIds.remove(cat.id);
                            }
                          });
                        },
                      ),
                  ],
                ),

                const SizedBox(height: 14),

                Text(s.tagsLabel,
                    style: Theme.of(context).textTheme.titleSmall),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    for (final tag in provider.tags)
                      FilterChip(
                        label: Text('#${tag.name}'),
                        selected: _tagIds.contains(tag.id),
                        onSelected: (sel) {
                          setState(() {
                            if (sel) {
                              _tagIds.add(tag.id);
                            } else {
                              _tagIds.remove(tag.id);
                            }
                          });
                        },
                      ),
                  ],
                ),

                const SizedBox(height: 22),

                Row(
                  children: [
                    Expanded(
                      child: Text(
                        s.ingredientsHeader(_ingredients.length),
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                      ),
                      onPressed: () => _promptAddSection(s),
                      icon: const Icon(Icons.segment_rounded, size: 17),
                      label: Text(s.addSectionBtn),
                    ),
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                      ),
                      onPressed: () => _openSubRecipePicker(provider, s),
                      icon: Icon(Icons.layers_rounded,
                          size: 17, color: sem.prepBadge),
                      label: Text(
                        s.addSubRecipeBtn,
                        style: TextStyle(color: sem.prepBadge),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                for (var i = 0; i < _ingredients.length; i++)
                  _buildIngredientRow(i, provider, sem, cs, s),

                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () => setState(() {
                    final lastSection = _ingredients.isNotEmpty
                        ? _ingredients.last.sectionCtrl.text.trim()
                        : '';
                    _ingredients.add(
                      _EditableIngredient.empty(
                        defaultUnit: UnitConverterService.defaultUnitForLocale(
                          s.localeCode,
                        ),
                        section: lastSection.isEmpty ? null : lastSection,
                      ),
                    );
                  }),
                  icon: const Icon(Icons.add_rounded),
                  label: Text(s.addIngredientBtn),
                ),

                const SizedBox(height: 24),

                Text(
                  s.stepsHeader(
                    ChefFormatters.stepsCount(
                      _steps.length,
                      localeCode: s.localeCode,
                    ),
                  ),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                for (var i = 0; i < _steps.length; i++)
                  _buildStepRow(i, cs, s),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () =>
                      setState(() => _steps.add(_EditableStep.empty())),
                  icon: const Icon(Icons.add_rounded),
                  label: Text(s.addStepBtn),
                ),

                const SizedBox(height: 22),

                Card(
                  child: Column(
                    children: [
                      SwitchListTile(
                        title: Text(s.manualNutritionSwitch),
                        subtitle: Text(s.manualNutritionSubtitle),
                        value: _useManualNutrition,
                        onChanged: (v) =>
                            setState(() => _useManualNutrition = v),
                      ),
                      if (_useManualNutrition)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                          child: Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _manKcalCtrl,
                                  keyboardType: TextInputType.number,
                                  decoration:
                                      InputDecoration(labelText: s.kcalLabel),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: TextField(
                                  controller: _manProtCtrl,
                                  keyboardType: TextInputType.number,
                                  decoration: InputDecoration(
                                      labelText: '${s.pShort} (${s.gUnit})'),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: TextField(
                                  controller: _manFatCtrl,
                                  keyboardType: TextInputType.number,
                                  decoration: InputDecoration(
                                      labelText: '${s.fShort} (${s.gUnit})'),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: TextField(
                                  controller: _manCarbsCtrl,
                                  keyboardType: TextInputType.number,
                                  decoration: InputDecoration(
                                      labelText: '${s.cShort} (${s.gUnit})'),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),

                const SizedBox(height: 14),
                TextFormField(
                  controller: _sourceUrlCtrl,
                  decoration: InputDecoration(
                    labelText: s.sourceUrlLabel,
                    hintText: 'https://...',
                    prefixIcon: const Icon(Icons.link_rounded),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildIngredientRow(
    int idx,
    AppProvider provider,
    ChefSemanticColors sem,
    ColorScheme cs,
    AppStrings s,
  ) {
    final item = _ingredients[idx];
    final dbMatch =
        item.subRecipeId == null && item.nameCtrl.text.trim().isNotEmpty
            ? provider.nutritionService.findEntry(item.nameCtrl.text)
            : null;
    final existingSections = <String>[];
    for (final ing in _ingredients) {
      final sec = ing.sectionCtrl.text.trim();
      if (sec.isNotEmpty && !existingSections.contains(sec)) {
        existingSections.add(sec);
      }
    }
    final hasAnySections = existingSections.isNotEmpty;

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Container(
        decoration: item.subRecipeId != null
            ? BoxDecoration(
                border: Border(
                  left: BorderSide(color: sem.prepBadge, width: 3.5),
                ),
              )
            : null,
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (hasAnySections) ...[
              TextFormField(
                controller: item.sectionCtrl,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  isDense: true,
                  labelText: s.sectionFieldLabel,
                  prefixIcon: const Icon(Icons.segment_rounded, size: 17),
                  suffixIcon: item.sectionCtrl.text.trim().isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.close_rounded, size: 16),
                          onPressed: () =>
                              setState(() => item.sectionCtrl.clear()),
                        )
                      : null,
                ),
              ),
              if (item.sectionCtrl.text.trim().isEmpty) ...[
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    for (final sec in existingSections)
                      ActionChip(
                        visualDensity: VisualDensity.compact,
                        label: Text(sec, style: const TextStyle(fontSize: 11.5)),
                        onPressed: () => setState(() {
                          item.sectionCtrl.text = sec;
                        }),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 8),
            ],
            Row(
              children: [
                if (item.subRecipeId != null)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: PrepBadge(overlayStyle: false, label: s.prepShort),
                  ),
                Expanded(
                  child: TextFormField(
                    controller: item.nameCtrl,
                    readOnly: item.subRecipeId != null,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      labelText: s.ingredientNumber(idx + 1),
                      hintText: s.ingredientNameHint,
                      suffixIcon: item.subRecipeId == null
                          ? IconButton(
                              tooltip: s.nutritionDb,
                              icon: const Icon(Icons.search_rounded, size: 19),
                              onPressed: () =>
                                  _openNutritionDbPicker(provider, item, s),
                            )
                          : null,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: s.delete,
                  icon: Icon(Icons.delete_outline_rounded, color: cs.error),
                  onPressed: _ingredients.length <= 1
                      ? null
                      : () {
                          setState(() {
                            _ingredients.removeAt(idx).dispose();
                          });
                        },
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  flex: 2,
                  child: TextFormField(
                    controller: item.amountCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(labelText: s.qtyShortLabel),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 2,
                  child: Builder(
                    builder: (_) {
                      final unitOptions = List<String>.from(
                        UnitConverterService.editorUnitsForLocale(s.localeCode),
                      );
                      final localizedCurrent =
                          UnitConverterService.localizeUnit(
                        item.unit,
                        s.localeCode,
                      );
                      final currentUnit = localizedCurrent.trim().isNotEmpty
                          ? localizedCurrent
                          : UnitConverterService.defaultUnitForLocale(
                              s.localeCode,
                            );
                      if (!unitOptions.contains(currentUnit)) {
                        unitOptions.insert(0, currentUnit);
                      }
                      return DropdownButtonFormField<String>(
                        key: ValueKey(
                          'unit_${item.id}_${s.localeCode}_$currentUnit',
                        ),
                        initialValue: currentUnit,
                        decoration: InputDecoration(labelText: s.unitShortLabel),
                        items: [
                          for (final u in unitOptions)
                            DropdownMenuItem(value: u, child: Text(u)),
                        ],
                        onChanged: (v) {
                          if (v != null) setState(() => item.unit = v);
                        },
                      );
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 3,
                  child: TextFormField(
                    controller: item.noteCtrl,
                    decoration: InputDecoration(
                      labelText: s.noteFieldLabel,
                      hintText: s.noteFieldHint,
                    ),
                  ),
                ),
              ],
            ),
            if (dbMatch != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  '✓ ${dbMatch.canonicalName} · ${dbMatch.per100g.calories.round()} ${s.kcalUnit}/100${s.gUnit}',
                  style: TextStyle(fontSize: 11.5, color: cs.secondary),
                ),
              ),
            if (provider.settings.isProMode) ...[
              const SizedBox(height: 4),
              InkWell(
                onTap: () => setState(() => item.showLosses = !item.showLosses),
                borderRadius: BorderRadius.circular(ChefTokens.radiusXs),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        item.showLosses
                            ? Icons.expand_less_rounded
                            : Icons.tune_rounded,
                        size: 16,
                        color: cs.primary,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        s.isEn
                            ? 'Losses % (Gross→Net / Cook)'
                            : '% потерь (Брутто→Нетто / ужарка)',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: cs.primary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (item.showLosses) ...[
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: item.coldLossCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: InputDecoration(
                          labelText: s.coldLossLabel,
                          hintText: '0',
                          suffixText: '%',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextFormField(
                        controller: item.hotLossCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                          signed: true,
                        ),
                        decoration: InputDecoration(
                          labelText: s.hotLossLabel,
                          hintText: '0',
                          suffixText: '%',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    ActionChip(
                      visualDensity: VisualDensity.compact,
                      label: Text(s.presetVegPeel),
                      onPressed: () =>
                          setState(() => item.coldLossCtrl.text = '20'),
                    ),
                    ActionChip(
                      visualDensity: VisualDensity.compact,
                      label: Text(s.presetMeatFry),
                      onPressed: () =>
                          setState(() => item.hotLossCtrl.text = '28'),
                    ),
                    ActionChip(
                      visualDensity: VisualDensity.compact,
                      label: Text(s.presetGrainBoil),
                      onPressed: () =>
                          setState(() => item.hotLossCtrl.text = '-150'),
                    ),
                  ],
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildStepRow(int idx, ColorScheme cs, AppStrings s) {
    final step = _steps[idx];
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 13,
                  backgroundColor: cs.primaryContainer,
                  child: Text(
                    '${idx + 1}',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: cs.onPrimaryContainer,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  s.stepLabel(idx + 1),
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const Spacer(),
                if (idx > 0)
                  IconButton(
                    icon: const Icon(Icons.arrow_upward_rounded, size: 18),
                    onPressed: () {
                      setState(() {
                        final moved = _steps.removeAt(idx);
                        _steps.insert(idx - 1, moved);
                      });
                    },
                  ),
                if (idx < _steps.length - 1)
                  IconButton(
                    icon: const Icon(Icons.arrow_downward_rounded, size: 18),
                    onPressed: () {
                      setState(() {
                        final moved = _steps.removeAt(idx);
                        _steps.insert(idx + 1, moved);
                      });
                    },
                  ),
                IconButton(
                  tooltip: s.delete,
                  icon: Icon(Icons.delete_outline_rounded, color: cs.error),
                  onPressed: _steps.length <= 1
                      ? null
                      : () {
                          setState(() {
                            _steps.removeAt(idx).dispose();
                          });
                        },
                ),
              ],
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: step.instructionCtrl,
              minLines: 2,
              maxLines: 5,
              decoration: InputDecoration(
                hintText: s.stepInstructionHint,
              ),
              onChanged: (text) {
                if (step.timerMinCtrl.text.isEmpty &&
                    step.timerSecCtrl.text.isEmpty) {
                  final detected = IngredientParser.extractTimerSeconds(text);
                  if (detected != null && detected > 0) {
                    step.timerMinCtrl.text = (detected ~/ 60).toString();
                    step.timerSecCtrl.text = (detected % 60).toString();
                  }
                }
              },
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                const Icon(Icons.timer_outlined, size: 18),
                const SizedBox(width: 6),
                Text(s.timerColon),
                const SizedBox(width: 8),
                SizedBox(
                  width: 72,
                  child: TextField(
                    controller: step.timerMinCtrl,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      isDense: true,
                      hintText: '0',
                      suffixText: s.isEn ? 'm' : 'м',
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: 72,
                  child: TextField(
                    controller: step.timerSecCtrl,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      isDense: true,
                      hintText: '0',
                      suffixText: s.isEn ? 's' : 'с',
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: step.tipCtrl,
              decoration: InputDecoration(
                isDense: true,
                labelText: s.chefTipLabel,
                prefixIcon:
                    const Icon(Icons.tips_and_updates_outlined, size: 18),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickPhoto(ImageSource source, AppStrings s) async {
    try {
      final picker = ImagePicker();
      final XFile? file = await picker.pickImage(
        source: source,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 72,
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (bytes.lengthInBytes > 450 * 1024 && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              s.isEn
                  ? 'Photo is large (>450 KB). Smaller images or URLs are recommended on Web.'
                  : 'Фото довольно крупное (>450 КБ). На Web рекомендуется использовать сжатые фото или URL.',
            ),
          ),
        );
      }
      setState(() {
        _photoBase64 = base64Encode(bytes);
        _photoUrl = null;
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${s.isEn ? 'Failed to pick photo' : 'Не удалось выбрать фото'}: $e',
            ),
          ),
        );
      }
    }
  }

  Future<void> _pickChefLabelCover(AppStrings s) async {
    const styles = [
      ('bottle', Icons.liquor_rounded),
      ('jar', Icons.inventory_2_rounded),
      ('sauce', Icons.soup_kitchen_rounded),
      ('pan', Icons.local_fire_department_rounded),
      ('dessert', Icons.cake_rounded),
      ('plate', Icons.dinner_dining_rounded),
      ('ramen', Icons.ramen_dining_rounded),
      ('fish', Icons.set_meal_rounded),
      ('bakery', Icons.bakery_dining_rounded),
      ('herb', Icons.eco_rounded),
      ('drink', Icons.local_cafe_rounded),
      ('icecream', Icons.icecream_rounded),
    ];
    const palette = [
      'D9542A', // Terracotta / Miso / Tomato
      'F59E0B', // Mango / Saffron / Honey
      'E11D48', // Crab / Chili / Berry
      '0D9488', // Herb / Prep Teal
      '4F46E5', // Indigo / Berry
      '334155', // Soy / Espresso / Slate
    ];

    var selectedStyle = 'bottle';
    var selectedHex = palette.first;
    final currentUrl = _photoUrl ?? '';
    if (currentUrl.startsWith('label:')) {
      final parts = currentUrl.split(':');
      if (parts.length >= 2) selectedStyle = parts[1];
      if (parts.length >= 3) selectedHex = parts[2].replaceAll('#', '');
    }

    final result = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final cs = Theme.of(ctx).colorScheme;
          final spec = 'label:$selectedStyle:$selectedHex';
          final preview = Recipe(
            id: 'label_preview',
            title: _titleCtrl.text.trim().isEmpty
                ? (s.isEn ? 'Signature Sauce' : 'Фирменный соус')
                : _titleCtrl.text.trim(),
            photoUrl: spec,
            isPrep: _isPrep,
            createdAt: DateTime.now(),
            updatedAt: DateTime.now(),
          );
          return SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    s.chefLabelCoverTitle,
                    style: Theme.of(ctx).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    s.chefLabelCoverSubtitle,
                    style: Theme.of(ctx).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 12),
                  Center(
                    child: SizedBox(
                      width: 120,
                      height: 120,
                      child: RecipeCover(
                        recipe: preview,
                        borderRadius:
                            BorderRadius.circular(ChefTokens.radiusCard),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  GridView.count(
                    crossAxisCount: 6,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 8,
                    childAspectRatio: 1.15,
                    children: [
                      for (final st in styles)
                        InkWell(
                          borderRadius:
                              BorderRadius.circular(ChefTokens.radiusSm),
                          onTap: () =>
                              setSheetState(() => selectedStyle = st.$1),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 120),
                            decoration: BoxDecoration(
                              color: selectedStyle == st.$1
                                  ? cs.primaryContainer
                                  : cs.surfaceContainerHigh,
                              borderRadius:
                                  BorderRadius.circular(ChefTokens.radiusSm),
                              border: Border.all(
                                color: selectedStyle == st.$1
                                    ? cs.primary
                                    : cs.outlineVariant,
                                width: selectedStyle == st.$1 ? 1.8 : 1,
                              ),
                            ),
                            child: Icon(
                              st.$2,
                              size: 22,
                              color: selectedStyle == st.$1
                                  ? cs.onPrimaryContainer
                                  : cs.onSurfaceVariant,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 10,
                    runSpacing: 8,
                    children: [
                      for (final hex in palette)
                        GestureDetector(
                          onTap: () => setSheetState(() => selectedHex = hex),
                          child: Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: Color(int.parse('FF$hex', radix: 16)),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: selectedHex == hex
                                    ? cs.onSurface
                                    : Colors.transparent,
                                width: 2.5,
                              ),
                            ),
                            child: selectedHex == hex
                                ? const Icon(Icons.check_rounded,
                                    size: 18, color: Colors.white)
                                : null,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    height: 46,
                    child: FilledButton(
                      onPressed: () => Navigator.pop(ctx, spec),
                      child: Text(s.applyBtn),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );

    if (result != null && mounted) {
      setState(() {
        _photoUrl = result;
        _photoBase64 = null;
      });
    }
  }

  Future<void> _promptPhotoUrl(AppStrings s) async {
    final ctrl = TextEditingController(text: _photoUrl ?? '');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.photoUrlBtn),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'https://images.unsplash.com/...',
          ),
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
      final url = ctrl.text.trim();
      setState(() {
        _photoUrl = url.isEmpty ? null : url;
        if (_photoUrl != null) _photoBase64 = null;
      });
    }
    ctrl.dispose();
  }

  Future<void> _openSubRecipePicker(AppProvider provider, AppStrings s) async {
    final currentId = widget.initialRecipe?.id;
    final preps =
        provider.prepRecipes.where((r) => r.id != currentId).toList();

    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                s.isEn
                    ? 'Insert PREP as ingredient'
                    : 'Вставить ЗАГОТОВКУ как ингредиент',
                style: Theme.of(ctx).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              if (preps.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 20),
                  child: Text(
                    s.isEn
                        ? 'No preps available yet. Create a recipe marked as PREP first.'
                        : 'Нет доступных заготовок. Создайте рецепт с флагом «Это ЗАГОТОВКА».',
                  ),
                )
              else
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 340),
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: preps.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (_, idx) {
                      final prep = preps[idx];
                      final nut = provider.getRecipeNutrition(prep);
                      return ListTile(
                        leading:
                            PrepBadge(overlayStyle: false, label: s.prepShort),
                        title: Text(prep.title),
                        subtitle: Text(
                          '${nut.per100g.calories.round()} ${s.kcalUnit}/100${s.gUnit} · ~${ChefFormatters.formatWeightCompact(nut.effectiveYieldGrams, localeCode: s.localeCode)}',
                        ),
                        onTap: () {
                          setState(() {
                            _ingredients.add(
                              _EditableIngredient(
                                id: _uuid.v4(),
                                nameCtrl:
                                    TextEditingController(text: prep.title),
                                amountCtrl: TextEditingController(text: '100'),
                                unit: UnitConverterService.defaultUnitForLocale(
                                  s.localeCode,
                                ),
                                noteCtrl: TextEditingController(
                                  text: s.isEn ? 'prep' : 'заготовка',
                                ),
                                subRecipeId: prep.id,
                              ),
                            );
                          });
                          Navigator.pop(ctx);
                        },
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openNutritionDbPicker(
    AppProvider provider,
    _EditableIngredient target,
    AppStrings s,
  ) async {
    var query = target.nameCtrl.text;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final matches = provider.nutritionService.searchDatabase(query);
          return SafeArea(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                16,
                0,
                16,
                MediaQuery.of(ctx).viewInsets.bottom + 16,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    autofocus: true,
                    controller: TextEditingController(text: query)
                      ..selection =
                          TextSelection.collapsed(offset: query.length),
                    decoration: InputDecoration(
                      hintText: s.searchProductHint,
                      prefixIcon: const Icon(Icons.search_rounded),
                    ),
                    onChanged: (v) => setSheetState(() => query = v),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 320,
                    child: ListView.builder(
                      itemCount: matches.length,
                      itemBuilder: (_, idx) {
                        final entry = matches[idx];
                        return ListTile(
                          dense: true,
                          title: Text(entry.canonicalName),
                          subtitle: Text(
                            '${entry.category} · ${s.pShort} ${ChefFormatters.formatNumber(entry.per100g.protein)} / ${s.fShort} ${ChefFormatters.formatNumber(entry.per100g.fat)} / ${s.cShort} ${ChefFormatters.formatNumber(entry.per100g.carbs)}',
                          ),
                          trailing: Text(
                            '${entry.per100g.calories.round()} ${s.kcalUnit}',
                            style: ChefTextStyles.ingredientQty(ctx),
                          ),
                          onTap: () {
                            setState(() {
                              target.nameCtrl.text = entry.canonicalName;
                            });
                            Navigator.pop(ctx);
                          },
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

  Future<void> _promptAddSection(AppStrings s) async {
    final sectionName = await showDialog<String>(
      context: context,
      builder: (_) => _SectionNameDialog(strings: s),
    );
    if (sectionName == null || sectionName.isEmpty || !mounted) return;
    setState(() {
      if (_ingredients.isNotEmpty &&
          _ingredients.last.nameCtrl.text.trim().isEmpty &&
          _ingredients.last.sectionCtrl.text.trim().isEmpty) {
        _ingredients.last.sectionCtrl.text = sectionName;
      } else {
        _ingredients.add(
          _EditableIngredient.empty(
            defaultUnit: UnitConverterService.defaultUnitForLocale(s.localeCode),
            section: sectionName,
          ),
        );
      }
    });
  }

  Future<void> _save(AppProvider provider) async {
    if (!_formKey.currentState!.validate()) return;

    final now = DateTime.now().toUtc();
    final ingredients = _ingredients
        .where((e) => e.nameCtrl.text.trim().isNotEmpty)
        .map((e) => Ingredient(
              id: e.id,
              name: e.nameCtrl.text.trim(),
              amount: double.tryParse(
                    e.amountCtrl.text.trim().replaceAll(',', '.'),
                  ) ??
                  0,
              unit: e.unit,
              subRecipeId: e.subRecipeId,
              note: e.noteCtrl.text.trim().isEmpty
                  ? null
                  : e.noteCtrl.text.trim(),
              section: e.sectionCtrl.text.trim().isEmpty
                  ? null
                  : e.sectionCtrl.text.trim(),
              coldLossPercent: (double.tryParse(
                        e.coldLossCtrl.text.trim().replaceAll(',', '.'),
                      ) ??
                      0.0)
                  .clamp(0.0, 95.0),
              hotLossPercent: (double.tryParse(
                        e.hotLossCtrl.text.trim().replaceAll(',', '.'),
                      ) ??
                      0.0)
                  .clamp(-300.0, 90.0),
            ))
        .toList();

    final steps = <RecipeStep>[];
    for (final s in _steps) {
      final text = s.instructionCtrl.text.trim();
      if (text.isEmpty) continue;
      final mins = int.tryParse(s.timerMinCtrl.text.trim()) ?? 0;
      final secs = int.tryParse(s.timerSecCtrl.text.trim()) ?? 0;
      final totalSec = mins * 60 + secs;
      steps.add(
        RecipeStep(
          id: s.id,
          order: steps.length + 1,
          instruction: text,
          timerSeconds: totalSec > 0 ? totalSec : null,
          tip: s.tipCtrl.text.trim().isEmpty ? null : s.tipCtrl.text.trim(),
          section: s.section,
        ),
      );
    }

    NutritionInfo? manualNut;
    if (_useManualNutrition) {
      double parseD(TextEditingController c) =>
          double.tryParse(c.text.trim().replaceAll(',', '.')) ?? 0;
      manualNut = NutritionInfo(
        calories: parseD(_manKcalCtrl),
        protein: parseD(_manProtCtrl),
        fat: parseD(_manFatCtrl),
        carbs: parseD(_manCarbsCtrl),
      );
    }

    final yieldParsed =
        double.tryParse(_yieldCtrl.text.trim().replaceAll(',', '.'));

    final recipe = Recipe(
      id: widget.initialRecipe?.id ?? _uuid.v4(),
      title: _titleCtrl.text.trim(),
      description: _descCtrl.text.trim(),
      categoryIds: _categoryIds.toList(),
      tagIds: _tagIds.toList(),
      bookId: _bookId,
      photoUrl: _photoUrl,
      photoBase64: _photoBase64,
      placeholderColorIndex: _colorIndex,
      prepTimeMinutes:
          (int.tryParse(_prepMinCtrl.text.trim()) ?? 0).clamp(0, 1440),
      cookTimeMinutes:
          (int.tryParse(_cookMinCtrl.text.trim()) ?? 0).clamp(0, 1440),
      servings: (int.tryParse(_servingsCtrl.text.trim()) ?? 4).clamp(1, 500),
      targetYieldGrams:
          (yieldParsed != null && yieldParsed > 0) ? yieldParsed : null,
      isFavorite: widget.initialRecipe?.isFavorite ?? false,
      isPrep: _isPrep,
      isImported: widget.initialRecipe?.isImported ?? false,
      sourceUrl: _sourceUrlCtrl.text.trim().isEmpty
          ? null
          : _sourceUrlCtrl.text.trim(),
      ingredients: ingredients,
      steps: steps,
      manualNutritionOverride: manualNut,
      createdAt: widget.initialRecipe?.createdAt ?? now,
      updatedAt: now,
      lastViewedAt: widget.initialRecipe?.lastViewedAt,
      viewCount: widget.initialRecipe?.viewCount ?? 0,
    );

    await provider.saveRecipe(recipe);
    if (!mounted) return;
    Navigator.pop(context, recipe);
  }
}

class _EditableIngredient {
  static const _uuid = Uuid();
  final String id;
  final TextEditingController nameCtrl;
  final TextEditingController amountCtrl;
  String unit;
  final TextEditingController noteCtrl;
  final TextEditingController sectionCtrl;
  final TextEditingController coldLossCtrl;
  final TextEditingController hotLossCtrl;
  bool showLosses;
  final String? subRecipeId;

  _EditableIngredient({
    required this.id,
    required this.nameCtrl,
    required this.amountCtrl,
    required this.unit,
    required this.noteCtrl,
    TextEditingController? sectionCtrl,
    TextEditingController? coldLossCtrl,
    TextEditingController? hotLossCtrl,
    this.showLosses = false,
    this.subRecipeId,
  })  : sectionCtrl = sectionCtrl ?? TextEditingController(),
        coldLossCtrl = coldLossCtrl ?? TextEditingController(),
        hotLossCtrl = hotLossCtrl ?? TextEditingController();

  factory _EditableIngredient.empty({
    String defaultUnit = 'г',
    String? section,
  }) =>
      _EditableIngredient(
        id: _uuid.v4(),
        nameCtrl: TextEditingController(),
        amountCtrl: TextEditingController(),
        unit: defaultUnit,
        noteCtrl: TextEditingController(),
        sectionCtrl: TextEditingController(text: section ?? ''),
      );

  factory _EditableIngredient.fromModel(Ingredient m) => _EditableIngredient(
        id: m.id,
        nameCtrl: TextEditingController(text: m.name),
        amountCtrl: TextEditingController(
          text: m.amount > 0 ? ChefFormatters.formatNumber(m.amount) : '',
        ),
        unit: m.unit,
        noteCtrl: TextEditingController(text: m.note ?? ''),
        sectionCtrl: TextEditingController(text: m.section ?? ''),
        coldLossCtrl: TextEditingController(
          text: m.coldLossPercent != 0
              ? ChefFormatters.formatNumber(m.coldLossPercent)
              : '',
        ),
        hotLossCtrl: TextEditingController(
          text: m.hotLossPercent != 0
              ? ChefFormatters.formatNumber(m.hotLossPercent)
              : '',
        ),
        showLosses: m.hasLosses,
        subRecipeId: m.subRecipeId,
      );

  void dispose() {
    nameCtrl.dispose();
    amountCtrl.dispose();
    noteCtrl.dispose();
    sectionCtrl.dispose();
    coldLossCtrl.dispose();
    hotLossCtrl.dispose();
  }
}

class _EditableStep {
  static const _uuid = Uuid();
  final String id;
  final TextEditingController instructionCtrl;
  final TextEditingController timerMinCtrl;
  final TextEditingController timerSecCtrl;
  final TextEditingController tipCtrl;
  final String? section;

  _EditableStep({
    required this.id,
    required this.instructionCtrl,
    required this.timerMinCtrl,
    required this.timerSecCtrl,
    required this.tipCtrl,
    this.section,
  });

  factory _EditableStep.empty() => _EditableStep(
        id: _uuid.v4(),
        instructionCtrl: TextEditingController(),
        timerMinCtrl: TextEditingController(),
        timerSecCtrl: TextEditingController(),
        tipCtrl: TextEditingController(),
      );

  factory _EditableStep.fromModel(RecipeStep s) {
    final sec = s.timerSeconds ?? 0;
    return _EditableStep(
      id: s.id,
      instructionCtrl: TextEditingController(text: s.instruction),
      timerMinCtrl: TextEditingController(text: sec > 0 ? '${sec ~/ 60}' : ''),
      timerSecCtrl:
          TextEditingController(text: (sec % 60) > 0 ? '${sec % 60}' : ''),
      tipCtrl: TextEditingController(text: s.tip ?? ''),
      section: s.section,
    );
  }

  void dispose() {
    instructionCtrl.dispose();
    timerMinCtrl.dispose();
    timerSecCtrl.dispose();
    tipCtrl.dispose();
  }
}

class _SectionNameDialog extends StatefulWidget {
  final AppStrings strings;

  const _SectionNameDialog({required this.strings});

  @override
  State<_SectionNameDialog> createState() => _SectionNameDialogState();
}

class _SectionNameDialogState extends State<_SectionNameDialog> {
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.strings;
    return AlertDialog(
      title: Text(s.addSectionBtn),
      content: TextField(
        controller: _ctrl,
        autofocus: true,
        decoration: InputDecoration(labelText: s.sectionFieldLabel),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(s.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _ctrl.text.trim()),
          child: Text(s.add),
        ),
      ],
    );
  }
}
