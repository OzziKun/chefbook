import 'package:material_ui/material_ui.dart';

import '../l10n/app_strings.dart';
import '../models/nutrition_info.dart';
import '../models/recipe.dart';
import '../theme/chef_theme.dart';
import '../utils/formatters.dart';
import 'recipe_cover.dart';

/// Квадратная карточка рецепта для 2/3/4-колоночной сетки (Grid)
class RecipeGridCard extends StatelessWidget {
  final Recipe recipe;
  final String categorySubtitle;
  final NutritionCalculationResult nutrition;
  final VoidCallback onTap;
  final VoidCallback onToggleFavorite;

  const RecipeGridCard({
    super.key,
    required this.recipe,
    required this.categorySubtitle,
    required this.nutrition,
    required this.onTap,
    required this.onToggleFavorite,
  });

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final cs = Theme.of(context).colorScheme;
    final sem = ChefSemanticColors.of(context);
    final timeStr = ChefFormatters.formatDurationMinutes(
      recipe.totalTimeMinutes,
      localeCode: s.localeCode,
    );
    final kcal = nutrition.perServing.calories.round();

    return RepaintBoundary(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(ChefTokens.radiusCard),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(
              aspectRatio: 1,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Hero(
                    tag: 'recipe_cover_${recipe.id}',
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(ChefTokens.radiusCard),
                        border: Border.all(color: cs.outlineVariant, width: 1),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: RecipeCover(
                        recipe: recipe,
                        iconSize: 48,
                        cacheWidth: 420,
                      ),
                    ),
                  ),

                  // Верхний левый угол: бейдж «ЗАГОТОВКА» / «PREP»
                  if (recipe.isPrep)
                    const Positioned(
                      top: 8,
                      left: 8,
                      child: PrepBadge(overlayStyle: true),
                    ),

                  // Верхний правый угол: кнопка избранного (hit target 48x48, без тяжёлого BoxShadow)
                  Positioned(
                    top: 2,
                    right: 2,
                    child: SizedBox(
                      width: 48,
                      height: 48,
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: onToggleFavorite,
                          customBorder: const CircleBorder(),
                          child: Center(
                            child: AnimatedScale(
                              scale: recipe.isFavorite ? 1.08 : 1.0,
                              duration: const Duration(milliseconds: 160),
                              child: Container(
                                width: 34,
                                height: 34,
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.92),
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  recipe.isFavorite
                                      ? Icons.favorite_rounded
                                      : Icons.favorite_border_rounded,
                                  size: 19,
                                  color: recipe.isFavorite
                                      ? sem.favorite
                                      : const Color(0xFF4B5563),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),

                  // Нижний левый угол: пилюля Ккал
                  if (kcal > 0)
                    Positioned(
                      bottom: 8,
                      left: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: ChefPalette.photoPillScrim,
                          borderRadius:
                              BorderRadius.circular(ChefTokens.radiusPill),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 6,
                              height: 6,
                              decoration: const BoxDecoration(
                                color: ChefPalette.emeraldDark,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '$kcal ${s.kcalUnit}',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
                                fontFeatures: ChefTextStyles.tabular,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                  // Нижний правый угол: пилюля времени
                  if (timeStr.isNotEmpty)
                    Positioned(
                      bottom: 8,
                      right: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: ChefPalette.photoPillScrim,
                          borderRadius:
                              BorderRadius.circular(ChefTokens.radiusPill),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.schedule_rounded,
                              size: 12,
                              color: Colors.white,
                            ),
                            const SizedBox(width: 3),
                            Text(
                              timeStr,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
                                fontFeatures: ChefTextStyles.tabular,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 8, left: 2, right: 2),
              child: Text(
                recipe.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleSmall,
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 2, left: 2, right: 2),
              child: Text(
                categorySubtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Подробная горизонтальная карточка рецепта (List view) с выходом и полной строкой БЖУ
class RecipeListCard extends StatelessWidget {
  final Recipe recipe;
  final String categorySubtitle;
  final NutritionCalculationResult nutrition;
  final VoidCallback onTap;
  final VoidCallback onToggleFavorite;

  const RecipeListCard({
    super.key,
    required this.recipe,
    required this.categorySubtitle,
    required this.nutrition,
    required this.onTap,
    required this.onToggleFavorite,
  });

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final cs = Theme.of(context).colorScheme;
    final sem = ChefSemanticColors.of(context);
    final timeStr = ChefFormatters.formatDurationMinutes(
      recipe.totalTimeMinutes,
      localeCode: s.localeCode,
    );
    final perServ = nutrition.perServing;

    return RepaintBoundary(
      child: Card(
        elevation: 0,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(ChefTokens.radiusCard),
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Hero(
                  tag: 'recipe_cover_${recipe.id}',
                  child: SizedBox(
                    width: 84,
                    height: 84,
                    child: RecipeCover(
                      recipe: recipe,
                      iconSize: 32,
                      cacheWidth: 200,
                      borderRadius: BorderRadius.circular(ChefTokens.radiusSm),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              recipe.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                          ),
                          SizedBox(
                            width: 36,
                            height: 36,
                            child: IconButton(
                              padding: EdgeInsets.zero,
                              icon: Icon(
                                recipe.isFavorite
                                    ? Icons.favorite_rounded
                                    : Icons.favorite_border_rounded,
                                size: 20,
                                color: recipe.isFavorite
                                    ? sem.favorite
                                    : cs.onSurfaceVariant,
                              ),
                              onPressed: onToggleFavorite,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          if (recipe.isPrep) const PrepBadge(overlayStyle: false),
                          Text(
                            categorySubtitle,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 10,
                        runSpacing: 4,
                        children: [
                          if (timeStr.isNotEmpty)
                            _MetaChip(icon: Icons.schedule_rounded, text: timeStr),
                          _MetaChip(
                            icon: Icons.restaurant_menu_rounded,
                            text: ChefFormatters.servingsShort(
                              recipe.servings.toDouble(),
                              localeCode: s.localeCode,
                            ),
                          ),
                          if (nutrition.effectiveYieldGrams > 0)
                            _MetaChip(
                              icon: Icons.scale_rounded,
                              text: ChefFormatters.formatWeightCompact(
                                nutrition.effectiveYieldGrams,
                                localeCode: s.localeCode,
                              ),
                            ),
                        ],
                      ),
                      if (!perServ.isEmpty) ...[
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          children: [
                            _MacroDotText(
                              color: sem.kcal,
                              text: '${perServ.calories.round()} ${s.kcalUnit}',
                            ),
                            _MacroDotText(
                              color: sem.protein,
                              text:
                                  '${s.pShort} ${ChefFormatters.formatNumber(perServ.protein)}${s.gUnit}',
                            ),
                            _MacroDotText(
                              color: sem.fat,
                              text:
                                  '${s.fShort} ${ChefFormatters.formatNumber(perServ.fat)}${s.gUnit}',
                            ),
                            _MacroDotText(
                              color: sem.carbs,
                              text:
                                  '${s.cShort} ${ChefFormatters.formatNumber(perServ.carbs)}${s.gUnit}',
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
      ),
    );
  }
}

/// Компактная строка рецепта БЕЗ фото (3-й режим отображения: максимум рецептов на экране и ноль декодирования фото)
class RecipeCompactTile extends StatelessWidget {
  final Recipe recipe;
  final String categorySubtitle;
  final NutritionCalculationResult nutrition;
  final VoidCallback onTap;
  final VoidCallback onToggleFavorite;

  const RecipeCompactTile({
    super.key,
    required this.recipe,
    required this.categorySubtitle,
    required this.nutrition,
    required this.onTap,
    required this.onToggleFavorite,
  });

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final cs = Theme.of(context).colorScheme;
    final sem = ChefSemanticColors.of(context);
    final timeStr = ChefFormatters.formatDurationMinutes(
      recipe.totalTimeMinutes,
      localeCode: s.localeCode,
    );
    final kcal = nutrition.perServing.calories.round();
    final accentColors = ChefCardGradients.byIndex(recipe.placeholderColorIndex).colors;

    return RepaintBoundary(
      child: Material(
        color: cs.surfaceContainerLow,
        borderRadius: BorderRadius.circular(ChefTokens.radiusSm),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(ChefTokens.radiusSm),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(ChefTokens.radiusSm),
              border: Border.all(
                color: cs.outlineVariant.withValues(alpha: 0.6),
                width: 1,
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 4,
                  height: 34,
                  decoration: BoxDecoration(
                    color: recipe.isPrep ? sem.prepBadge : accentColors.first,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          if (recipe.isPrep) ...[
                            const PrepBadge(overlayStyle: false),
                            const SizedBox(width: 6),
                          ],
                          Expanded(
                            child: Text(
                              recipe.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context)
                                  .textTheme
                                  .titleSmall
                                  ?.copyWith(fontWeight: FontWeight.w600),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              categorySubtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ),
                          if (timeStr.isNotEmpty) ...[
                            Text(' · ', style: Theme.of(context).textTheme.bodySmall),
                            Icon(Icons.schedule_rounded,
                                size: 12, color: cs.onSurfaceVariant),
                            const SizedBox(width: 2),
                            Text(
                              timeStr,
                              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                    fontFeatures: ChefTextStyles.tabular,
                                  ),
                            ),
                          ],
                          if (kcal > 0) ...[
                            Text(' · ', style: Theme.of(context).textTheme.bodySmall),
                            Text(
                              '$kcal ${s.kcalUnit}',
                              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                    fontFeatures: ChefTextStyles.tabular,
                                  ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 4),
                SizedBox(
                  width: 34,
                  height: 34,
                  child: IconButton(
                    padding: EdgeInsets.zero,
                    icon: Icon(
                      recipe.isFavorite
                          ? Icons.favorite_rounded
                          : Icons.favorite_border_rounded,
                      size: 19,
                      color: recipe.isFavorite
                          ? sem.favorite
                          : cs.onSurfaceVariant,
                    ),
                    onPressed: onToggleFavorite,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MetaChip extends StatelessWidget {
  final IconData icon;
  final String text;
  const _MetaChip({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13, color: cs.onSurfaceVariant),
        const SizedBox(width: 3),
        Text(
          text,
          style: TextStyle(
            fontSize: 12,
            color: cs.onSurfaceVariant,
            fontFeatures: ChefTextStyles.tabular,
          ),
        ),
      ],
    );
  }
}

class _MacroDotText extends StatelessWidget {
  final Color color;
  final String text;
  const _MacroDotText({required this.color, required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(
          text,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: Theme.of(context).colorScheme.onSurface,
            fontFeatures: ChefTextStyles.tabular,
          ),
        ),
      ],
    );
  }
}
