import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../l10n/app_strings.dart';
import '../providers/app_provider.dart';
import '../services/recipe_search_service.dart';
import '../theme/chef_theme.dart';

/// Модальная шторка гибридного онлайн-поиска фотографий блюда
/// (1000.menu / прокси Pexels & Unsplash + Wikimedia Commons + TheMealDB).
class OnlinePhotoSearchSheet extends StatefulWidget {
  final String initialQuery;

  const OnlinePhotoSearchSheet({
    super.key,
    this.initialQuery = '',
  });

  static Future<String?> show(
    BuildContext context, {
    String initialQuery = '',
  }) {
    return showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => OnlinePhotoSearchSheet(initialQuery: initialQuery),
    );
  }

  @override
  State<OnlinePhotoSearchSheet> createState() => _OnlinePhotoSearchSheetState();
}

class _OnlinePhotoSearchSheetState extends State<OnlinePhotoSearchSheet> {
  late final TextEditingController _queryCtrl;
  bool _isLoading = false;
  bool _hasSearched = false;
  List<DishPhotoSearchResult> _results = const [];

  @override
  void initState() {
    super.initState();
    _queryCtrl = TextEditingController(text: widget.initialQuery.trim());
    if (_queryCtrl.text.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _runSearch();
      });
    }
  }

  @override
  void dispose() {
    _queryCtrl.dispose();
    super.dispose();
  }

  Future<void> _runSearch([String? overrideQuery]) async {
    final q = (overrideQuery ?? _queryCtrl.text).trim();
    if (overrideQuery != null) {
      _queryCtrl.text = q;
    }
    if (q.isEmpty) return;

    setState(() {
      _isLoading = true;
      _hasSearched = true;
    });
    final provider = context.read<AppProvider>();
    final items = await provider.searchService.searchDishPhotos(
      q,
      searchProxyUrl: provider.settings.searchProxyUrl,
    );
    if (!mounted) return;
    setState(() {
      _results = items;
      _isLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final cs = Theme.of(context).colorScheme;
    final quickQueries = s.isEn
        ? const ['Pasta', 'Salmon', 'Chocolate cake', 'Burger', 'Ramen', 'Salad']
        : const ['Борщ', 'Паста', 'Лосось', 'Чизкейк', 'Том ям', 'Брауни'];

    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.82,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.image_search_rounded, color: cs.primary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        s.isEn
                            ? 'Search dish photos online'
                            : 'Поиск фото блюда в интернете',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        key: const Key('online_photo_search_input'),
                        controller: _queryCtrl,
                        textInputAction: TextInputAction.search,
                        onSubmitted: (_) => _runSearch(),
                        decoration: InputDecoration(
                          hintText: s.isEn
                              ? 'e.g. Miso eggplant or Pasta carbonara'
                              : 'Например: Паста карбонара или Брауни',
                          prefixIcon: const Icon(Icons.search_rounded),
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      key: const Key('online_photo_search_btn'),
                      onPressed: _isLoading ? null : () => _runSearch(),
                      child: Text(s.isEn ? 'Find' : 'Найти'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 34,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: quickQueries.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 6),
                    itemBuilder: (_, idx) {
                      final term = quickQueries[idx];
                      return ActionChip(
                        visualDensity: VisualDensity.compact,
                        label: Text(term),
                        onPressed: () => _runSearch(term),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _results.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.photo_library_outlined,
                                size: 48,
                                color: cs.onSurfaceVariant,
                              ),
                              const SizedBox(height: 10),
                              Text(
                                _hasSearched
                                    ? (s.isEn
                                        ? 'No photos found. Try a shorter dish name in EN or RU.'
                                        : 'Фото не найдены. Попробуйте более короткое название блюда.')
                                    : (s.isEn
                                        ? 'Enter a dish name to browse free food photos.\nSelected photo is saved as a lightweight URL.'
                                        : 'Введите название блюда, чтобы найти фото.\nВыбранное фото сохраняется как лёгкая ссылка без утяжеления бэкапа.'),
                                textAlign: TextAlign.center,
                                style: Theme.of(context)
                                    .textTheme
                                    .bodyMedium
                                    ?.copyWith(color: cs.onSurfaceVariant),
                              ),
                            ],
                          ),
                        ),
                      )
                    : LayoutBuilder(
                        builder: (context, constraints) {
                          final crossAxisCount =
                              constraints.maxWidth >= 600 ? 3 : 2;
                          return GridView.builder(
                            padding: const EdgeInsets.all(14),
                            gridDelegate:
                                SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: crossAxisCount,
                              crossAxisSpacing: 10,
                              mainAxisSpacing: 10,
                              childAspectRatio: 1.15,
                            ),
                            itemCount: _results.length,
                            itemBuilder: (_, idx) {
                              final item = _results[idx];
                              return InkWell(
                                borderRadius:
                                    BorderRadius.circular(ChefTokens.radiusCard),
                                onTap: () =>
                                    Navigator.pop(context, item.imageUrl),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(
                                      ChefTokens.radiusCard),
                                  child: Stack(
                                    fit: StackFit.expand,
                                    children: [
                                      Image.network(
                                        item.thumbnailUrl,
                                        fit: BoxFit.cover,
                                        errorBuilder: (_, _, _) => Container(
                                          color: cs.surfaceContainerHighest,
                                          child: Icon(
                                            Icons.broken_image_outlined,
                                            color: cs.onSurfaceVariant,
                                          ),
                                        ),
                                      ),
                                      const DecoratedBox(
                                        decoration: BoxDecoration(
                                          gradient: LinearGradient(
                                            begin: Alignment.topCenter,
                                            end: Alignment.bottomCenter,
                                            colors: [
                                              Colors.transparent,
                                              Color(0xB8000000),
                                            ],
                                            stops: [0.45, 1.0],
                                          ),
                                        ),
                                      ),
                                      Positioned(
                                        top: 6,
                                        left: 6,
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 6,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: const Color(0x99000000),
                                            borderRadius: BorderRadius.circular(
                                                ChefTokens.radiusPill),
                                          ),
                                          child: Text(
                                            item.sourceName,
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 10,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                      ),
                                      Positioned(
                                        left: 8,
                                        right: 8,
                                        bottom: 6,
                                        child: Text(
                                          item.title,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}
