import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../l10n/app_strings.dart';
import '../models/category.dart';
import '../models/recipe_tag.dart';
import '../providers/app_provider.dart';
import '../theme/chef_theme.dart';
import '../utils/icon_mapper.dart';

/// Управление категориями и метками рецептов (CRUD)
class CategoriesTagsScreen extends StatefulWidget {
  const CategoriesTagsScreen({super.key});

  @override
  State<CategoriesTagsScreen> createState() => _CategoriesTagsScreenState();
}

class _CategoriesTagsScreenState extends State<CategoriesTagsScreen>
    with SingleTickerProviderStateMixin {
  static const _uuid = Uuid();
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final s = AppStrings.forCode(provider.settings.localeCode);

    return Scaffold(
      appBar: AppBar(
        title: Text(s.categoriesAndTags),
        bottom: TabBar(
          controller: _tabController,
          tabs: [
            Tab(text: s.categoriesTab(provider.categories.length)),
            Tab(text: s.tagsTab(provider.tags.length)),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          if (_tabController.index == 0) {
            _openCategoryDialog(context, provider, s);
          } else {
            _openTagDialog(context, provider, s);
          }
        },
        icon: const Icon(Icons.add_rounded),
        label: Text(s.create),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildCategoriesList(context, provider, s),
          _buildTagsList(context, provider, s),
        ],
      ),
    );
  }

  Widget _buildCategoriesList(
    BuildContext context,
    AppProvider provider,
    AppStrings s,
  ) {
    final cs = Theme.of(context).colorScheme;
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
      itemCount: provider.categories.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, idx) {
        final cat = provider.categories[idx];
        final count = provider.countRecipesInCategory(cat.id);
        return Card(
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: Color(cat.colorValue).withValues(alpha: 0.2),
              child: Icon(
                ChefIconMapper.fromName(cat.iconName),
                color: Color(cat.colorValue),
                size: 20,
              ),
            ),
            title: Text(s.categoryName(cat.id, cat.name)),
            subtitle: Text(s.categoryCountSubtitle(count, cat.isSystem)),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: s.edit,
                  icon: const Icon(Icons.edit_outlined, size: 20),
                  onPressed: () =>
                      _openCategoryDialog(context, provider, s, existing: cat),
                ),
                if (!cat.isSystem)
                  IconButton(
                    tooltip: s.delete,
                    icon: Icon(Icons.delete_outline_rounded,
                        size: 20, color: cs.error),
                    onPressed: () => provider.deleteCategory(cat.id),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildTagsList(
    BuildContext context,
    AppProvider provider,
    AppStrings s,
  ) {
    final cs = Theme.of(context).colorScheme;
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
      itemCount: provider.tags.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, idx) {
        final tag = provider.tags[idx];
        return Card(
          child: ListTile(
            leading: CircleAvatar(
              radius: 16,
              backgroundColor: Color(tag.colorValue).withValues(alpha: 0.2),
              child: Icon(
                Icons.label_rounded,
                size: 18,
                color: Color(tag.colorValue),
              ),
            ),
            title: Text('#${tag.name}'),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: s.edit,
                  icon: const Icon(Icons.edit_outlined, size: 20),
                  onPressed: () =>
                      _openTagDialog(context, provider, s, existing: tag),
                ),
                IconButton(
                  tooltip: s.delete,
                  icon: Icon(Icons.delete_outline_rounded,
                      size: 20, color: cs.error),
                  onPressed: () => provider.deleteTag(tag.id),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _openCategoryDialog(
    BuildContext context,
    AppProvider provider,
    AppStrings s, {
    Category? existing,
  }) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    var iconName = existing?.iconName ?? 'restaurant';
    var colorValue = existing?.colorValue ?? 0xFFF06A3E;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          title: Text(existing == null ? s.newCategory : s.editCategory),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: nameCtrl,
                  autofocus: true,
                  decoration: InputDecoration(labelText: s.nameLabel),
                ),
                const SizedBox(height: 14),
                Text(s.colorLabel, style: Theme.of(ctx).textTheme.bodySmall),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final c in ChefPalette.noteAccentColors)
                      GestureDetector(
                        onTap: () =>
                            setDlgState(() => colorValue = c.toARGB32()),
                        child: Container(
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(
                            color: c,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: colorValue == c.toARGB32()
                                  ? Theme.of(ctx).colorScheme.onSurface
                                  : Colors.transparent,
                              width: 2.5,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(s.iconLabel, style: Theme.of(ctx).textTheme.bodySmall),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final name in ChefIconMapper.availableNames.take(12))
                      ChoiceChip(
                        label: Icon(ChefIconMapper.fromName(name), size: 18),
                        selected: iconName == name,
                        onSelected: (_) => setDlgState(() => iconName = name),
                      ),
                  ],
                ),
              ],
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
      ),
    );

    if (ok == true && nameCtrl.text.trim().isNotEmpty) {
      await provider.saveCategory(
        Category(
          id: existing?.id ?? _uuid.v4(),
          name: nameCtrl.text.trim(),
          iconName: iconName,
          colorValue: colorValue,
          isSystem: existing?.isSystem ?? false,
        ),
      );
    }
    nameCtrl.dispose();
  }

  Future<void> _openTagDialog(
    BuildContext context,
    AppProvider provider,
    AppStrings s, {
    RecipeTag? existing,
  }) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    var colorValue = existing?.colorValue ?? 0xFF38BDF8;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          title: Text(existing == null ? s.newTag : s.editTag),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: nameCtrl,
                autofocus: true,
                decoration: InputDecoration(
                  labelText: s.tagNameLabel,
                  prefixText: '#',
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final c in ChefPalette.noteAccentColors)
                    GestureDetector(
                      onTap: () => setDlgState(() => colorValue = c.toARGB32()),
                      child: Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: c,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: colorValue == c.toARGB32()
                                ? Theme.of(ctx).colorScheme.onSurface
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
      ),
    );

    if (ok == true && nameCtrl.text.trim().isNotEmpty) {
      await provider.saveTag(
        RecipeTag(
          id: existing?.id ?? _uuid.v4(),
          name: nameCtrl.text.trim(),
          colorValue: colorValue,
        ),
      );
    }
    nameCtrl.dispose();
  }
}
