import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../l10n/app_strings.dart';
import '../models/meal_plan_entry.dart';
import '../models/nutrition_info.dart';
import '../models/recipe.dart';
import '../providers/app_provider.dart';
import '../theme/chef_theme.dart';
import '../utils/formatters.dart';
import '../widgets/recipe_cover.dart';
import 'recipe_detail_screen.dart';

/// Экран календаря меню и плана заготовок
class CalendarScreen extends StatefulWidget {
  final VoidCallback? onOpenDrawer;

  const CalendarScreen({super.key, this.onOpenDrawer});

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  static const _uuid = Uuid();
  late DateTime _selectedDate;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _selectedDate = DateTime(now.year, now.month, now.day);
  }

  DateTime get _weekStart {
    final diff = _selectedDate.weekday - 1;
    return _selectedDate.subtract(Duration(days: diff));
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final s = AppStrings.forCode(provider.settings.localeCode);
    final cs = Theme.of(context).colorScheme;
    final sem = ChefSemanticColors.of(context);

    final weekDays = List.generate(
      7,
      (i) => _weekStart.add(Duration(days: i)),
    );
    final dayEntries = provider.entriesForDate(_selectedDate);

    var dayMacros = NutritionInfo.zero;
    for (final entry in dayEntries) {
      final recipe = provider.getRecipeById(entry.recipeId);
      if (recipe == null) continue;
      final nut = provider.getRecipeNutrition(recipe);
      dayMacros = dayMacros + nut.perServing;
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
        title: Text(
          ChefFormatters.formatMonthYear(
            _selectedDate,
            localeCode: s.localeCode,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              final now = DateTime.now();
              setState(() {
                _selectedDate = DateTime(now.year, now.month, now.day);
              });
            },
            child: Text(s.today),
          ),
          IconButton(
            tooltip: s.sendWeekToShoppingTooltip,
            icon: const Icon(Icons.add_shopping_cart_rounded),
            onPressed: () => _sendToShoppingDialog(context, provider, s),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 960),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
                child: Row(
                  children: [
                    IconButton(
                      tooltip: s.prevWeek,
                      icon: const Icon(Icons.chevron_left_rounded),
                      onPressed: () => setState(() {
                        _selectedDate =
                            _selectedDate.subtract(const Duration(days: 7));
                      }),
                    ),
                    Expanded(
                      child: Row(
                        children: [
                          for (final day in weekDays)
                            Expanded(
                              child: _DayCell(
                                date: day,
                                localeCode: s.localeCode,
                                isSelected: _isSameDay(day, _selectedDate),
                                isToday: _isSameDay(day, DateTime.now()),
                                entriesCount:
                                    provider.entriesForDate(day).length,
                                onTap: () =>
                                    setState(() => _selectedDate = day),
                              ),
                            ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: s.nextWeek,
                      icon: const Icon(Icons.chevron_right_rounded),
                      onPressed: () => setState(() {
                        _selectedDate =
                            _selectedDate.add(const Duration(days: 7));
                      }),
                    ),
                  ],
                ),
              ),

              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: cs.surfaceContainer,
                    borderRadius: BorderRadius.circular(ChefTokens.radiusSm),
                    border: Border.all(color: cs.outlineVariant),
                  ),
                  child: Wrap(
                    spacing: 12,
                    runSpacing: 4,
                    alignment: WrapAlignment.spaceBetween,
                    children: [
                      Text(
                        s.dayDishesCount(
                          ChefFormatters.formatShortDate(
                            _selectedDate,
                            localeCode: s.localeCode,
                          ),
                          dayEntries.length,
                        ),
                        style: Theme.of(context).textTheme.labelMedium,
                      ),
                      Text(
                        '${dayMacros.calories.round()} ${s.kcalUnit} · '
                        '${s.pShort} ${ChefFormatters.formatNumber(dayMacros.protein)}${s.gUnit} · '
                        '${s.fShort} ${ChefFormatters.formatNumber(dayMacros.fat)}${s.gUnit} · '
                        '${s.cShort} ${ChefFormatters.formatNumber(dayMacros.carbs)}${s.gUnit}',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: sem.kcal,
                          fontFeatures: ChefTextStyles.tabular,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),

              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 110),
                  children: [
                    for (final mt in MealType.values)
                      _buildMealSection(
                        context,
                        provider,
                        mt,
                        dayEntries.where((e) => e.mealType == mt).toList(),
                        s,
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

  Widget _buildMealSection(
    BuildContext context,
    AppProvider provider,
    MealType type,
    List<MealPlanEntry> entries,
    AppStrings s,
  ) {
    final cs = Theme.of(context).colorScheme;
    final sem = ChefSemanticColors.of(context);
    final isPrepSlot = type == MealType.prep;

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                _mealIcon(type),
                size: 18,
                color: isPrepSlot ? sem.prepBadge : cs.primary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  s.mealTypeLabel(type).toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        letterSpacing: 0.6,
                        color: isPrepSlot ? sem.prepBadge : cs.onSurface,
                      ),
                ),
              ),
              TextButton.icon(
                onPressed: () => _pickRecipeForMeal(context, provider, type, s),
                icon: const Icon(Icons.add_rounded, size: 17),
                label: Text(isPrepSlot ? s.addPrepSlot : s.addDishSlot),
              ),
            ],
          ),
          if (entries.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              decoration: BoxDecoration(
                color: cs.surfaceContainerLow,
                borderRadius: BorderRadius.circular(ChefTokens.radiusCard),
                border: Border.all(color: cs.outlineVariant),
              ),
              child: Text(
                s.nothingPlannedYet,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            )
          else
            for (final entry in entries)
              _buildEntryCard(context, provider, entry, s),
        ],
      ),
    );
  }

  Widget _buildEntryCard(
    BuildContext context,
    AppProvider provider,
    MealPlanEntry entry,
    AppStrings s,
  ) {
    final recipe = provider.getRecipeById(entry.recipeId);
    if (recipe == null) return const SizedBox.shrink();
    final nutrition = provider.getRecipeNutrition(recipe);
    final cs = Theme.of(context).colorScheme;

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => RecipeDetailScreen(recipeId: recipe.id),
            ),
          );
        },
        borderRadius: BorderRadius.circular(ChefTokens.radiusCard),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            children: [
              SizedBox(
                width: 56,
                height: 56,
                child: RecipeCover(
                  recipe: recipe,
                  iconSize: 24,
                  cacheWidth: 160,
                  borderRadius: BorderRadius.circular(ChefTokens.radiusSm),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        if (recipe.isPrep)
                          Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: PrepBadge(
                                overlayStyle: false, label: s.prepShort),
                          ),
                        Expanded(
                          child: Text(
                            recipe.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${ChefFormatters.servingsCount(entry.servings, localeCode: s.localeCode)} · '
                      '${nutrition.perServing.calories.round()} ${s.kcalUnit}/${s.isEn ? 'srv.' : 'порц.'}'
                      '${entry.note != null ? ' · ${entry.note}' : ''}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: s.removeFromPlan,
                icon: Icon(Icons.close_rounded,
                    size: 19, color: cs.onSurfaceVariant),
                onPressed: () => provider.removeMealPlanEntry(entry.id),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _pickRecipeForMeal(
    BuildContext context,
    AppProvider provider,
    MealType mealType,
    AppStrings s,
  ) async {
    final candidates = mealType == MealType.prep
        ? [
            ...provider.prepRecipes,
            ...provider.recipes.where((r) => !r.isPrep),
          ]
        : provider.recipes;

    Recipe? selected = candidates.isNotEmpty ? candidates.first : null;
    int servings = selected?.servings ?? 4;
    final noteCtrl = TextEditingController();

    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          return SafeArea(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                16,
                0,
                16,
                MediaQuery.of(ctx).viewInsets.bottom + 20,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${s.mealTypeLabel(mealType)} (${ChefFormatters.formatShortDate(_selectedDate, localeCode: s.localeCode)})',
                    style: Theme.of(ctx).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 12),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 260),
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: candidates.length,
                      itemBuilder: (_, idx) {
                        final r = candidates[idx];
                        final isSel = selected?.id == r.id;
                        return ListTile(
                          dense: true,
                          selected: isSel,
                          selectedTileColor:
                              Theme.of(ctx).colorScheme.primaryContainer,
                          shape: RoundedRectangleBorder(
                            borderRadius:
                                BorderRadius.circular(ChefTokens.radiusSm),
                          ),
                          leading: SizedBox(
                            width: 40,
                            height: 40,
                            child: RecipeCover(
                              recipe: r,
                              iconSize: 18,
                              cacheWidth: 120,
                              borderRadius:
                                  BorderRadius.circular(ChefTokens.radiusXs),
                            ),
                          ),
                          title: Text(r.title,
                              maxLines: 1, overflow: TextOverflow.ellipsis),
                          subtitle: Text(
                            provider.categoryNamesFor(r,
                                localeCode: s.localeCode),
                          ),
                          onTap: () {
                            setSheetState(() {
                              selected = r;
                              servings = r.servings;
                            });
                          },
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Text(s.servingsColon),
                      const SizedBox(width: 12),
                      IconButton.filledTonal(
                        onPressed: servings > 1
                            ? () => setSheetState(() => servings--)
                            : null,
                        icon: const Icon(Icons.remove_rounded, size: 18),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Text(
                          '$servings',
                          style: ChefTextStyles.weightHero(ctx),
                        ),
                      ),
                      IconButton.filledTonal(
                        onPressed: () => setSheetState(() => servings++),
                        icon: const Icon(Icons.add_rounded, size: 18),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: noteCtrl,
                    decoration: InputDecoration(
                      labelText: s.shiftNoteLabel,
                    ),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: FilledButton(
                      onPressed: selected == null
                          ? null
                          : () => Navigator.pop(ctx, true),
                      child: Text(s.scheduleBtn),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );

    if (ok == true && selected != null) {
      await provider.addMealPlanEntry(
        MealPlanEntry(
          id: _uuid.v4(),
          date: _selectedDate,
          mealType: mealType,
          recipeId: selected!.id,
          servings: servings,
          note: noteCtrl.text.trim().isEmpty ? null : noteCtrl.text.trim(),
        ),
      );
    }
    noteCtrl.dispose();
  }

  Future<void> _sendToShoppingDialog(
    BuildContext context,
    AppProvider provider,
    AppStrings s,
  ) async {
    final choice = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.toShoppingListTitle),
        content: Text(s.toShoppingListBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(s.cancel),
          ),
          FilledButton.tonal(
            onPressed: () => Navigator.pop(ctx, 'day'),
            child: Text(
              s.forDateBtn(
                ChefFormatters.formatShortDate(
                  _selectedDate,
                  localeCode: s.localeCode,
                ),
              ),
            ),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, 'week'),
            child: Text(s.forWholeWeekBtn),
          ),
        ],
      ),
    );

    if (choice == null) return;
    final start = choice == 'day' ? _selectedDate : _weekStart;
    final end = choice == 'day'
        ? _selectedDate
        : _weekStart.add(const Duration(days: 6));
    final count = await provider.sendMealPlanRangeToShopping(start, end);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          count > 0 ? s.addedToShoppingMsg(count) : s.noPlannedDishesInRange,
        ),
      ),
    );
  }

  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  IconData _mealIcon(MealType type) {
    switch (type) {
      case MealType.breakfast:
        return Icons.free_breakfast_rounded;
      case MealType.lunch:
        return Icons.lunch_dining_rounded;
      case MealType.dinner:
        return Icons.dinner_dining_rounded;
      case MealType.prep:
        return Icons.layers_rounded;
    }
  }
}

class _DayCell extends StatelessWidget {
  final DateTime date;
  final String localeCode;
  final bool isSelected;
  final bool isToday;
  final int entriesCount;
  final VoidCallback onTap;

  const _DayCell({
    required this.date,
    required this.localeCode,
    required this.isSelected,
    required this.isToday,
    required this.entriesCount,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(ChefTokens.radiusSm),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
        decoration: BoxDecoration(
          color: isSelected
              ? cs.primary
              : (isToday ? cs.primaryContainer : Colors.transparent),
          borderRadius: BorderRadius.circular(ChefTokens.radiusSm),
        ),
        child: Column(
          children: [
            Text(
              ChefFormatters.formatWeekdayShort(date, localeCode: localeCode),
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: isSelected ? cs.onPrimary : cs.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '${date.day}',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: isSelected ? cs.onPrimary : cs.onSurface,
                fontFeatures: ChefTextStyles.tabular,
              ),
            ),
            const SizedBox(height: 4),
            SizedBox(
              height: 6,
              child: entriesCount > 0
                  ? Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        for (var i = 0; i < entriesCount.clamp(1, 3); i++)
                          Container(
                            width: 4.5,
                            height: 4.5,
                            margin: const EdgeInsets.symmetric(horizontal: 1),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: isSelected ? cs.onPrimary : cs.secondary,
                            ),
                          ),
                      ],
                    )
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}
