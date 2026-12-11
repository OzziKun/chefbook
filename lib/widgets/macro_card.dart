import 'package:material_ui/material_ui.dart';

import '../l10n/app_strings.dart';
import '../models/nutrition_info.dart';
import '../theme/chef_theme.dart';
import '../utils/formatters.dart';

enum NutritionDisplayScope { per100g, perServing, total }

/// Карточка БЖУ и калорийности с пропорциональной полосой и переключателем (100 г / Порция / Весь)
class MacroSummaryCard extends StatefulWidget {
  final NutritionCalculationResult result;
  final double scaleFactor;
  final VoidCallback? onResolveMissing;
  final VoidCallback? onEditManual;

  const MacroSummaryCard({
    super.key,
    required this.result,
    this.scaleFactor = 1.0,
    this.onResolveMissing,
    this.onEditManual,
  });

  @override
  State<MacroSummaryCard> createState() => _MacroSummaryCardState();
}

class _MacroSummaryCardState extends State<MacroSummaryCard> {
  NutritionDisplayScope _scope = NutritionDisplayScope.perServing;

  NutritionInfo get _activeInfo {
    switch (_scope) {
      case NutritionDisplayScope.per100g:
        return widget.result.per100g;
      case NutritionDisplayScope.perServing:
        return widget.result.perServing;
      case NutritionDisplayScope.total:
        return widget.result.total.scale(widget.scaleFactor);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final cs = Theme.of(context).colorScheme;
    final sem = ChefSemanticColors.of(context);
    final info = _activeInfo;

    final pKcal = (info.protein * 4).clamp(0.0, double.infinity);
    final fKcal = (info.fat * 9).clamp(0.0, double.infinity);
    final cKcal = (info.carbs * 4).clamp(0.0, double.infinity);
    final sumKcal = pKcal + fKcal + cKcal;

    final scaledYield = widget.result.effectiveYieldGrams * widget.scaleFactor;
    final rawWeight = widget.result.totalRawWeightGrams * widget.scaleFactor;
    final shrinkagePct = rawWeight > 0 && scaledYield > 0
        ? (((scaledYield - rawWeight) / rawWeight) * 100).round()
        : 0;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    s.macrosTitle,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                if (widget.onEditManual != null)
                  IconButton(
                    tooltip: s.editMacrosManualTooltip,
                    icon: Icon(
                      widget.result.isManualOverride
                          ? Icons.edit_note_rounded
                          : Icons.tune_rounded,
                      size: 20,
                      color: widget.result.isManualOverride
                          ? cs.primary
                          : cs.onSurfaceVariant,
                    ),
                    onPressed: widget.onEditManual,
                  ),
              ],
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: SegmentedButton<NutritionDisplayScope>(
                showSelectedIcon: false,
                style: ButtonStyle(
                  visualDensity: VisualDensity.compact,
                  textStyle: WidgetStatePropertyAll(
                    Theme.of(context).textTheme.labelMedium,
                  ),
                ),
                segments: [
                  ButtonSegment(
                    value: NutritionDisplayScope.per100g,
                    label: Text(s.per100g),
                  ),
                  ButtonSegment(
                    value: NutritionDisplayScope.perServing,
                    label: Text(s.perServing),
                  ),
                  ButtonSegment(
                    value: NutritionDisplayScope.total,
                    label: Text(s.totalYield),
                  ),
                ],
                selected: {_scope},
                onSelectionChanged: (set) {
                  setState(() => _scope = set.first);
                },
              ),
            ),
            const SizedBox(height: 14),

            // 8dp пропорциональная полоса БЖУ
            ClipRRect(
              borderRadius: BorderRadius.circular(ChefTokens.radiusPill),
              child: SizedBox(
                height: 8,
                child: sumKcal <= 0
                    ? Container(color: cs.surfaceContainerHighest)
                    : Row(
                        children: [
                          if (pKcal > 0)
                            Expanded(
                              flex:
                                  (pKcal * 100 / sumKcal).round().clamp(1, 100),
                              child: Container(color: sem.protein),
                            ),
                          if (pKcal > 0 && (fKcal > 0 || cKcal > 0))
                            const SizedBox(width: 2),
                          if (fKcal > 0)
                            Expanded(
                              flex:
                                  (fKcal * 100 / sumKcal).round().clamp(1, 100),
                              child: Container(color: sem.fat),
                            ),
                          if (fKcal > 0 && cKcal > 0) const SizedBox(width: 2),
                          if (cKcal > 0)
                            Expanded(
                              flex:
                                  (cKcal * 100 / sumKcal).round().clamp(1, 100),
                              child: Container(color: sem.carbs),
                            ),
                        ],
                      ),
              ),
            ),
            const SizedBox(height: 14),

            // 4 плитки БЖУ
            Row(
              children: [
                Expanded(
                  child: _MacroTile(
                    value: info.calories.round().toString(),
                    label: s.kcalLabel,
                    color: sem.kcal,
                    bgColor: sem.kcalBg,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _MacroTile(
                    value: '${ChefFormatters.formatNumber(info.protein)} ${s.gUnit}',
                    label: s.proteinLabel,
                    color: sem.protein,
                    bgColor: sem.proteinBg,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _MacroTile(
                    value: '${ChefFormatters.formatNumber(info.fat)} ${s.gUnit}',
                    label: s.fatLabel,
                    color: sem.fat,
                    bgColor: sem.fatBg,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _MacroTile(
                    value: '${ChefFormatters.formatNumber(info.carbs)} ${s.gUnit}',
                    label: s.carbsLabel,
                    color: sem.carbs,
                    bgColor: sem.carbsBg,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 12),
            Row(
              children: [
                Icon(Icons.scale_outlined, size: 15, color: cs.onSurfaceVariant),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    scaledYield > 0
                        ? s.yieldLine(
                            ChefFormatters.formatWeight(
                              scaledYield,
                              localeCode: s.localeCode,
                            ),
                            shrinkagePct,
                          )
                        : s.addWeightsForYield,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
                if (widget.result.isManualOverride)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: cs.primaryContainer,
                      borderRadius: BorderRadius.circular(ChefTokens.radiusXs),
                    ),
                    child: Text(
                      s.manualBadge,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: cs.onPrimaryContainer,
                      ),
                    ),
                  ),
              ],
            ),

            if (widget.result.hasCircularSubRecipe) ...[
              const SizedBox(height: 8),
              Text(
                s.circularSubRecipeWarning,
                style: TextStyle(fontSize: 12, color: cs.error),
              ),
            ],

            if (widget.result.unmatchedIngredientsCount > 0 &&
                !widget.result.isManualOverride) ...[
              const SizedBox(height: 10),
              InkWell(
                onTap: widget.onResolveMissing,
                borderRadius: BorderRadius.circular(ChefTokens.radiusSm),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(
                    color: sem.fatBg,
                    borderRadius: BorderRadius.circular(ChefTokens.radiusSm),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.warning_amber_rounded,
                          size: 16, color: sem.fat),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          s.unmatchedNutritionWarning(
                            widget.result.unmatchedIngredientsCount,
                            widget.result.unmatchedNames.take(2).join(', '),
                          ),
                          style: TextStyle(
                            fontSize: 12,
                            color: cs.onSurface,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (widget.onResolveMissing != null)
                        Text(
                          s.specifyAction,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: sem.fat,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _MacroTile extends StatelessWidget {
  final String value;
  final String label;
  final Color color;
  final Color bgColor;

  const _MacroTile({
    required this.value,
    required this.label,
    required this.color,
    required this.bgColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(ChefTokens.radiusSm),
      ),
      child: Column(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: color,
                fontFeatures: ChefTextStyles.tabular,
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
