import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../l10n/app_strings.dart';
import '../providers/app_provider.dart';
import '../theme/chef_theme.dart';
import '../utils/formatters.dart';
import '../widgets/recipe_cover.dart';
import 'recipe_detail_screen.dart';

/// Экран истории недавно просмотренных техкарт
class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final s = AppStrings.forCode(provider.settings.localeCode);
    final items = provider.recentlyViewedRecipes;
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(s.viewHistory),
        actions: [
          if (items.isNotEmpty)
            TextButton(
              onPressed: provider.clearViewHistory,
              child: Text(s.clear),
            ),
        ],
      ),
      body: items.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.history_rounded, size: 56, color: cs.outline),
                    const SizedBox(height: 12),
                    Text(
                      s.historyEmptyTitle,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      s.historyEmptySubtitle,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            )
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 820),
                child: ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: items.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, idx) {
                    final recipe = items[idx];
                    return Card(
                      child: ListTile(
                        leading: SizedBox(
                          width: 52,
                          height: 52,
                          child: RecipeCover(
                            recipe: recipe,
                            iconSize: 22,
                            cacheWidth: 160,
                            borderRadius:
                                BorderRadius.circular(ChefTokens.radiusSm),
                          ),
                        ),
                        title: Text(
                          recipe.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(
                          '${provider.categoryNamesFor(recipe, localeCode: s.localeCode)} · '
                          '${ChefFormatters.formatRelativeTime(recipe.lastViewedAt, localeCode: s.localeCode)}',
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) =>
                                  RecipeDetailScreen(recipeId: recipe.id),
                            ),
                          );
                        },
                      ),
                    );
                  },
                ),
              ),
            ),
    );
  }
}
