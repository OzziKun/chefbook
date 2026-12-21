import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/curated_search_catalog.dart';
import '../l10n/app_strings.dart';
import '../models/app_settings.dart';
import '../models/recipe.dart';
import '../providers/app_provider.dart';
import '../services/recipe_importer_service.dart';
import '../theme/chef_theme.dart';
import '../utils/formatters.dart';
import '../widgets/ai_credits_badge.dart';
import '../widgets/recipe_cover.dart';
import '../widgets/voice_dictation_sheet.dart';
import 'recipe_detail_screen.dart';
import 'recipe_editor_screen.dart';
import 'recipe_preview_screen.dart';
import 'settings_screen.dart';

/// Экран импорта рецептов по ссылке (URL / TikTok / Reels / Shorts), из текста, поиска и по фото
class ImportSearchScreen extends StatefulWidget {
  final int initialTab; // 0 = По ссылке, 1 = Из текста, 2 = Поиск, 3 = По фото
  final String? initialUrl;
  final String? initialRawText;
  final bool autoStartImport;

  const ImportSearchScreen({
    super.key,
    this.initialTab = 0,
    this.initialUrl,
    this.initialRawText,
    this.autoStartImport = false,
  });

  @override
  State<ImportSearchScreen> createState() => _ImportSearchScreenState();
}

class _ImportSearchScreenState extends State<ImportSearchScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  // Вкладка 1: URL / TikTok / Reels / Shorts
  final _urlCtrl = TextEditingController();
  bool _autoTranslate = false;
  bool _isImportingUrl = false;
  List<String> _urlProgress = [];
  RecipeImportResult? _urlResult;

  // Вкладка 2: Из текста
  final _rawTextCtrl = TextEditingController();
  bool _isParsingText = false;
  RecipeImportResult? _textResult;

  // Вкладка 3: Поиск в интернете
  final _searchCtrl = TextEditingController();
  bool _isSearching = false;
  List<RecipeSearchResult> _searchResults = [];
  String? _importingResultId;

  // Вкладка 4: Сканер фото рецепта (книга, тетрадка, скриншот)
  final List<({Uint8List bytes, String mimeType})> _scanImages = [];
  bool _isScanningPhoto = false;
  bool _scanTranslate = false;
  String? _scanError;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 4,
      vsync: this,
      initialIndex: widget.initialTab.clamp(0, 3),
    );
    _autoTranslate = context.read<AppProvider>().settings.autoTranslateImports;
    _scanTranslate = _autoTranslate;
    _searchResults = CuratedSearchCatalog.searchLocalCurated('');

    if (widget.initialUrl != null && widget.initialUrl!.trim().isNotEmpty) {
      _urlCtrl.text = widget.initialUrl!.trim();
    }
    if (widget.initialRawText != null &&
        widget.initialRawText!.trim().isNotEmpty) {
      _rawTextCtrl.text = widget.initialRawText!.trim();
    }

    if (widget.autoStartImport) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final provider = context.read<AppProvider>();
        final s = AppStrings.read(context);
        if (widget.initialTab == 0 && _urlCtrl.text.trim().isNotEmpty) {
          _runUrlImport(provider, s);
        } else if (widget.initialTab == 1 &&
            _rawTextCtrl.text.trim().isNotEmpty) {
          _runRawTextImport(provider);
        }
      });
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    _urlCtrl.dispose();
    _rawTextCtrl.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(s.importSearchTitle),
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          tabs: [
            Tab(icon: const Icon(Icons.link_rounded, size: 18), text: s.tabByUrl),
            Tab(icon: const Icon(Icons.notes_rounded, size: 18), text: s.tabFromText),
            Tab(icon: const Icon(Icons.public_rounded, size: 18), text: s.tabWebSearch),
            Tab(
              icon: const Icon(Icons.document_scanner_rounded, size: 18),
              text: s.isEn ? 'Photo scan' : 'По фото',
            ),
          ],
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 880),
          child: TabBarView(
            controller: _tabController,
            children: [
              _buildUrlTab(context, s),
              _buildRawTextTab(context, s),
              _buildWebSearchTab(context, s),
              _buildPhotoScanTab(context, s),
            ],
          ),
        ),
      ),
    );
  }

  // ==================== ВКЛАДКА 1: ИМПОРТ ПО ССЫЛКЕ ====================
  Widget _buildUrlTab(BuildContext context, AppStrings s) {
    final provider = context.watch<AppProvider>();
    final cs = Theme.of(context).colorScheme;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          s.pasteUrlHeading,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 6),
        Text(
          s.pasteUrlDesc,
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final badge in [
              'TikTok',
              'Instagram Reels',
              'YouTube Shorts',
              s.isEn ? 'Websites' : 'Сайты',
            ])
              Chip(
                visualDensity: VisualDensity.compact,
                label: Text(
                  badge,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _urlCtrl,
                keyboardType: TextInputType.url,
                decoration: const InputDecoration(
                  hintText:
                      'https://tiktok.com/... / https://instagram.com/reel/... / https://eda.ru/...',
                  prefixIcon: Icon(Icons.link_rounded),
                ),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              height: 48,
              child: FilledButton.tonalIcon(
                onPressed: () async {
                  final clip = await Clipboard.getData(Clipboard.kTextPlain);
                  if (clip?.text != null && clip!.text!.trim().isNotEmpty) {
                    setState(() => _urlCtrl.text = clip.text!.trim());
                  }
                },
                icon: const Icon(Icons.content_paste_rounded, size: 18),
                label: Text(s.pasteBtn),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(s.translateToRuSwitch),
          subtitle: Text(
            provider.settings.hasAiKey
                ? '${provider.settings.aiProvider.label} (${provider.settings.aiModel})'
                : (provider.settings.hasEffectiveAiAccess
                    ? (s.isEn
                        ? 'Built-in AI: ${provider.settings.freeAiCreditsRemaining}/${AppSettings.defaultFreeAiCredits} free left'
                        : 'Встроенный ИИ: осталось ${provider.settings.freeAiCreditsRemaining} из ${AppSettings.defaultFreeAiCredits}')
                    : (s.isEn
                        ? 'No AI credits left — free parser preserves original language'
                        : 'AI-запросы закончились — бесплатный парсер сохранит язык оригинала')),
          ),
          value: _autoTranslate,
          onChanged: (v) => setState(() => _autoTranslate = v),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 52,
          child: FilledButton.icon(
            onPressed: _isImportingUrl ? null : () => _runUrlImport(provider, s),
            icon: _isImportingUrl
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.bolt_rounded),
            label: Text(
                _isImportingUrl ? s.extractingRecipeBtn : s.extractRecipeBtn),
          ),
        ),

        if (_urlProgress.isNotEmpty) ...[
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    s.parseLog,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 8),
                  for (final step in _urlProgress)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Row(
                        children: [
                          Icon(
                            Icons.check_circle_outline_rounded,
                            size: 16,
                            color: cs.secondary,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              step,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],

        if (_urlResult?.error != null) ...[
          const SizedBox(height: 14),
          Card(
            color: cs.errorContainer,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Text(
                _urlResult!.error!,
                style: TextStyle(color: cs.onErrorContainer),
              ),
            ),
          ),
        ],

        if (_urlResult?.recipe != null) ...[
          const SizedBox(height: 14),
          _buildDraftPreviewCard(context, provider, _urlResult!, s),
        ],
      ],
    );
  }

  Future<void> _runUrlImport(AppProvider provider, AppStrings s) async {
    final url = _urlCtrl.text.trim();
    if (url.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.pasteUrlSnack)),
      );
      return;
    }

    setState(() {
      _isImportingUrl = true;
      _urlProgress = [];
      _urlResult = null;
    });

    try {
      final result = await provider.importerService.importFromUrl(
        url: url,
        settings: provider.settings,
        translateToTargetLanguage: _autoTranslate,
        targetLocale: provider.settings.localeCode,
        onProgress: (step) {
          if (mounted) {
            setState(() => _urlProgress = [..._urlProgress, step]);
          }
        },
      );

      if (!mounted) return;
      if (result.usedAiFallback) {
        await provider.consumeFreeAiCreditIfNeeded();
        if (!mounted) return;
      }
      setState(() {
        _isImportingUrl = false;
        _urlResult = result;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isImportingUrl = false;
        _urlResult = RecipeImportResult(
          progressSteps: _urlProgress,
          error: s.isEn
              ? 'Failed to extract recipe: $e'
              : 'Не удалось извлечь рецепт: $e',
        );
      });
    }
  }

  // ==================== ВКЛАДКА 2: ИЗ ТЕКСТА ====================
  Widget _buildRawTextTab(BuildContext context, AppStrings s) {
    final provider = context.watch<AppProvider>();
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                s.pasteTextHeading,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            const SizedBox(width: 8),
            FilledButton.tonalIcon(
              style: FilledButton.styleFrom(
                visualDensity: VisualDensity.compact,
              ),
              onPressed: () async {
                final dictated = await VoiceDictationSheet.showForText(context);
                if (!mounted ||
                    dictated == null ||
                    dictated.trim().isEmpty) {
                  return;
                }
                final existing = _rawTextCtrl.text.trim();
                setState(() {
                  _rawTextCtrl.text = existing.isEmpty
                      ? dictated.trim()
                      : '$existing\n${dictated.trim()}';
                });
              },
              icon: const Icon(Icons.mic_rounded, size: 18),
              label: Text(s.dictateWithVoiceBtn),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          s.pasteTextDesc,
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _rawTextCtrl,
          minLines: 8,
          maxLines: 14,
          decoration: InputDecoration(
            hintText: s.isEn
                ? 'Chanterelle Pasta\n\nIngredients:\n200 g pasta\n250 g chanterelles\n150 ml heavy cream\n\nSteps:\n1. Boil pasta for 8 minutes.\n2. Saute mushrooms 6 minutes and add cream.'
                : 'Паста с лисичками\n\nИнгредиенты:\n200 г пасты\n250 г лисичек\n150 мл сливок 20%\n\nПриготовление:\n1. Отварить пасту 8 минут.\n2. Обжарить грибы 6 минут и влить сливки.',
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 48,
          child: FilledButton.icon(
            onPressed: _isParsingText ? null : () => _runRawTextImport(provider),
            icon: _isParsingText
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.auto_fix_high_rounded),
            label: Text(s.parseIntoCardBtn),
          ),
        ),
        if (_textResult?.error != null) ...[
          const SizedBox(height: 14),
          Card(
            color: Theme.of(context).colorScheme.errorContainer,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Text(
                _textResult!.error!,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onErrorContainer,
                ),
              ),
            ),
          ),
        ],
        if (_textResult?.recipe != null) ...[
          const SizedBox(height: 16),
          _buildDraftPreviewCard(context, provider, _textResult!, s),
        ],
      ],
    );
  }

  Future<void> _runRawTextImport(AppProvider provider) async {
    setState(() {
      _isParsingText = true;
      _textResult = null;
    });
    try {
      final res = await provider.importerService.importFromRawText(
        rawText: _rawTextCtrl.text,
        settings: provider.settings,
        translateToTargetLanguage: _autoTranslate,
        targetLocale: provider.settings.localeCode,
      );
      if (!mounted) return;
      if (res.usedAiFallback) {
        await provider.consumeFreeAiCreditIfNeeded();
        if (!mounted) return;
      }
      setState(() {
        _isParsingText = false;
        _textResult = res;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isParsingText = false;
        _textResult = RecipeImportResult(error: '$e');
      });
    }
  }

  // ==================== ВКЛАДКА 3: ПОИСК В ИНТЕРНЕТЕ ====================
  Widget _buildWebSearchTab(BuildContext context, AppStrings s) {
    final provider = context.watch<AppProvider>();
    final cs = Theme.of(context).colorScheme;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _searchCtrl,
                textInputAction: TextInputAction.search,
                onSubmitted: (q) => _runWebSearch(provider, q),
                decoration: InputDecoration(
                  hintText: s.webSearchHint,
                  prefixIcon: const Icon(Icons.search_rounded),
                ),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              height: 48,
              child: FilledButton(
                onPressed: _isSearching
                    ? null
                    : () => _runWebSearch(provider, _searchCtrl.text),
                child: Text(s.findBtn),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ActionChip(
                  avatar: const Icon(Icons.casino_outlined, size: 16),
                  label: Text(s.randomRecipeChip),
                  onPressed: _isSearching
                      ? null
                      : () async {
                          setState(() => _isSearching = true);
                          try {
                            final random = await provider.searchService
                                .fetchRandomInspiration();
                            if (!mounted) return;
                            setState(() {
                              _isSearching = false;
                              if (random != null) _searchResults = [random];
                            });
                          } catch (_) {
                            if (!mounted) return;
                            setState(() => _isSearching = false);
                          }
                        },
                ),
              ),
              for (final q in CuratedSearchCatalog.quickQueries)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ActionChip(
                    label: Text(q),
                    onPressed: () {
                      _searchCtrl.text = q;
                      _runWebSearch(provider, q);
                    },
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        if (_isSearching)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 40),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (_searchResults.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 32),
            child: Center(
              child: Text(
                s.nothingFoundSearch,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: cs.onSurfaceVariant,
                    ),
              ),
            ),
          )
        else
          for (final item in _searchResults)
            Card(
              margin: const EdgeInsets.only(bottom: 10),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => RecipePreviewScreen(
                        item: item,
                        translateToRussian: _autoTranslate,
                      ),
                    ),
                  );
                },
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(ChefTokens.radiusSm),
                        child: SizedBox(
                          width: 78,
                          height: 78,
                          child: item.prebuiltRecipe != null
                              ? RecipeCover(
                                  recipe: item.prebuiltRecipe!,
                                  iconSize: 28,
                                  cacheWidth: 200,
                                )
                              : (item.photoUrl != null &&
                                      item.photoUrl!.startsWith('http'))
                                  ? Image.network(
                                      item.photoUrl!,
                                      fit: BoxFit.cover,
                                      cacheWidth: 200,
                                      errorBuilder: (_, _, _) => Container(
                                        color: cs.surfaceContainerHigh,
                                        child:
                                            const Icon(Icons.restaurant_rounded),
                                      ),
                                    )
                                  : Container(
                                      color: cs.surfaceContainerHigh,
                                      child:
                                          const Icon(Icons.restaurant_rounded),
                                    ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.titleSmall,
                            ),
                            const SizedBox(height: 3),
                            Text(
                              '${item.sourceName} · ${item.subtitle}',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              alignment: WrapAlignment.end,
                              children: [
                                OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                    visualDensity: VisualDensity.compact,
                                    tapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                  ),
                                  onPressed: () {
                                    Navigator.of(context).push(
                                      MaterialPageRoute<void>(
                                        builder: (_) => RecipePreviewScreen(
                                          item: item,
                                          translateToRussian: _autoTranslate,
                                        ),
                                      ),
                                    );
                                  },
                                  icon: const Icon(
                                    Icons.visibility_outlined,
                                    size: 16,
                                  ),
                                  label: Text(s.previewBtn),
                                ),
                                FilledButton.tonalIcon(
                                  style: FilledButton.styleFrom(
                                    visualDensity: VisualDensity.compact,
                                    tapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                  ),
                                  onPressed: _importingResultId != null
                                      ? null
                                      : () => _importSearchResult(
                                            context,
                                            provider,
                                            item,
                                            s,
                                          ),
                                  icon: _importingResultId == item.id
                                      ? const SizedBox(
                                          width: 14,
                                          height: 14,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                          ),
                                        )
                                      : const Icon(
                                          Icons.download_rounded,
                                          size: 17,
                                        ),
                                  label: Text(
                                    item.sourceName == 'TheMealDB' &&
                                            provider.settings.hasAiKey &&
                                            _autoTranslate &&
                                            s.localeCode != 'en'
                                        ? s.translateAndImportBtn
                                        : s.importBtn,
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
              ),
            ),

        const SizedBox(height: 16),
        Text(
          s.portalsHint,
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final portal in const [
              (name: '1000.menu', url: 'https://1000.menu/cooking/search?ms=1&str='),
              (name: 'RussianFood', url: 'https://www.russianfood.com/search/simple/index.php?ssgrtype=bytype&sskw_title='),
              (name: 'Gastronom.ru', url: 'https://www.gastronom.ru/search?search='),
              (name: 'Serious Eats', url: 'https://www.seriouseats.com/search?q='),
            ])
              ActionChip(
                avatar: const Icon(Icons.open_in_new_rounded, size: 15),
                label: Text(portal.name),
                onPressed: () {
                  final q = Uri.encodeQueryComponent(
                    _searchCtrl.text.trim().isEmpty
                        ? (s.isEn ? 'pasta' : 'голубцы')
                        : _searchCtrl.text.trim(),
                  );
                  launchUrl(
                    Uri.parse('${portal.url}$q'),
                    mode: LaunchMode.externalApplication,
                  );
                },
              ),
          ],
        ),
      ],
    );
  }

  Future<void> _runWebSearch(AppProvider provider, String query) async {
    setState(() => _isSearching = true);
    try {
      final res = await provider.searchService.searchRecipes(
        query,
        searchProxyUrl: provider.settings.searchProxyUrl,
      );
      if (!mounted) return;
      setState(() {
        _isSearching = false;
        _searchResults = res;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isSearching = false);
    }
  }

  Future<void> _importSearchResult(
    BuildContext context,
    AppProvider provider,
    RecipeSearchResult item,
    AppStrings s,
  ) async {
    setState(() => _importingResultId = item.id);

    try {
      final resolved = await provider.searchService.resolveFullRecipe(
        item,
        settings: provider.settings,
        importer: provider.importerService,
        aiService: provider.aiService,
        translateToTargetLanguage: _autoTranslate,
        targetLocale: provider.settings.localeCode,
      );
      if (!context.mounted) return;
      if (resolved.recipe == null) {
        setState(() => _importingResultId = null);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(resolved.error ?? s.previewLoadErrorTitle)),
        );
        return;
      }

      final finalRecipe = resolved.recipe!;
      await provider.saveRecipe(finalRecipe);
      if (!context.mounted) return;
      setState(() => _importingResultId = null);

      ScaffoldMessenger.of(context).clearSnackBars();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          persist: false,
          duration: const Duration(seconds: 4),
          content: Text(s.importedSnack(finalRecipe.title)),
          action: SnackBarAction(
            label: s.open,
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => RecipeDetailScreen(recipeId: finalRecipe.id),
                ),
              );
            },
          ),
        ),
      );
    } catch (e) {
      if (!context.mounted) return;
      setState(() => _importingResultId = null);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${s.previewLoadErrorTitle}: $e')),
      );
    }
  }

  Widget _buildDraftPreviewCard(
    BuildContext context,
    AppProvider provider,
    RecipeImportResult result,
    AppStrings s,
  ) {
    final recipe = result.recipe!;
    final nutrition = provider.getRecipeNutrition(recipe);
    final cs = Theme.of(context).colorScheme;
    final sections = <String>[];
    for (final ing in recipe.ingredients) {
      final sec = ing.section?.trim();
      if (sec != null && sec.isNotEmpty && !sections.contains(sec)) {
        sections.add(sec);
      }
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 82,
                  height: 82,
                  child: RecipeCover(
                    recipe: recipe,
                    iconSize: 30,
                    cacheWidth: 200,
                    borderRadius: BorderRadius.circular(ChefTokens.radiusSm),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        recipe.title,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${ChefFormatters.ingredientsCount(recipe.ingredients.length, localeCode: s.localeCode)} · '
                        '${ChefFormatters.stepsCount(recipe.steps.length, localeCode: s.localeCode)}'
                        '${nutrition.perServing.calories > 0 ? ' · ~${nutrition.perServing.calories.round()} ${s.kcalUnit}' : ''}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      if (sections.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            for (final sec in sections)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: cs.secondaryContainer
                                      .withValues(alpha: 0.7),
                                  borderRadius: BorderRadius.circular(
                                    ChefTokens.radiusPill,
                                  ),
                                ),
                                child: Text(
                                  sec,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: cs.onSecondaryContainer,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                      if (result.isTranslated)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            (result.translatedToLocale ??
                                        (result.translatedToRussian
                                            ? 'ru'
                                            : s.localeCode)) ==
                                    'en'
                                ? '✓ Translated to English via AI'
                                : '✓ Переведено на русский через AI',
                            style: TextStyle(fontSize: 12, color: cs.secondary),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            if (result.needsAiKeyForTranslation) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: cs.surfaceContainer,
                  borderRadius: BorderRadius.circular(ChefTokens.radiusSm),
                ),
                child: Text(
                  s.isEn
                      ? 'Extracted in original language. Add a Gemini/OpenAI key in Settings for auto-translation.'
                      : 'Рецепт извлечён на языке оригинала. Добавьте бесплатный Gemini API ключ в Настройках для автоперевода.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            ],
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      final saved = await Navigator.of(context).push<Recipe>(
                        MaterialPageRoute<Recipe>(
                          builder: (_) =>
                              RecipeEditorScreen(initialRecipe: recipe),
                        ),
                      );
                      if (saved != null && context.mounted) {
                        Navigator.pop(context);
                      }
                    },
                    icon: const Icon(Icons.edit_outlined, size: 18),
                    label: Text(s.toEditorBtn),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () async {
                      await provider.saveRecipe(recipe);
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(s.savedSnack(recipe.title))),
                      );
                      Navigator.of(context).pushReplacement(
                        MaterialPageRoute<void>(
                          builder: (_) =>
                              RecipeDetailScreen(recipeId: recipe.id),
                        ),
                      );
                    },
                    icon: const Icon(Icons.check_rounded, size: 18),
                    label: Text(s.save),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ==================== ВКЛАДКА 4: СКАНЕР ФОТО РЕЦЕПТА ====================
  Widget _buildPhotoScanTab(BuildContext context, AppStrings s) {
    final provider = context.watch<AppProvider>();
    final cs = Theme.of(context).colorScheme;
    final hasAiAccess = provider.settings.hasEffectiveAiAccess;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          s.isEn
              ? 'Scan a cookbook page, note or screenshot'
              : 'Сканер книги, тетрадки или скриншота',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 6),
        Text(
          s.isEn
              ? 'Attach 1–3 photos of a recipe (or TikTok/Reels screenshot). AI will extract ingredients, steps, sections, and timers automatically.'
              : 'Прикрепите 1–3 фото страницы книги, рукописной тетрадки или скриншот из TikTok/Reels. ИИ автоматически соберёт ингредиенты, шаги, разделы и таймеры.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (!kIsWeb)
              FilledButton.tonalIcon(
                onPressed: _scanImages.length >= 3 || _isScanningPhoto
                    ? null
                    : () => _pickScanImage(ImageSource.camera, s),
                icon: const Icon(Icons.camera_alt_outlined, size: 18),
                label: Text(s.camera),
              ),
            FilledButton.tonalIcon(
              onPressed: _scanImages.length >= 3 || _isScanningPhoto
                  ? null
                  : () => _pickScanImage(ImageSource.gallery, s),
              icon: const Icon(Icons.photo_library_outlined, size: 18),
              label: Text(s.galleryFile),
            ),
          ],
        ),
        if (_scanImages.isNotEmpty) ...[
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (var i = 0; i < _scanImages.length; i++)
                Stack(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(ChefTokens.radiusCard),
                      child: Image.memory(
                        _scanImages[i].bytes,
                        width: 104,
                        height: 132,
                        fit: BoxFit.cover,
                      ),
                    ),
                    Positioned(
                      top: 4,
                      right: 4,
                      child: IconButton.filledTonal(
                        visualDensity: VisualDensity.compact,
                        onPressed: _isScanningPhoto
                            ? null
                            : () => setState(() => _scanImages.removeAt(i)),
                        icon: const Icon(Icons.close_rounded, size: 16),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ],
        const SizedBox(height: 12),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(s.translateToRuSwitch),
          subtitle: Text(
            provider.settings.hasAiKey
                ? '${provider.settings.aiProvider.label} (${provider.settings.aiModel})'
                : (hasAiAccess
                    ? (s.isEn
                        ? 'Built-in ChefBook AI (Gemini Flash-Lite)'
                        : 'Встроенный ИИ ChefBook (Gemini Flash-Lite)')
                    : (s.isEn
                        ? 'Free AI credits used up (configure in Settings)'
                        : 'Бесплатные AI-запросы закончились (см. Настройки)')),
          ),
          value: _scanTranslate,
          onChanged: (v) => setState(() => _scanTranslate = v),
        ),
        if (provider.settings.isUsingTrialAiCredits) ...[
          const SizedBox(height: 6),
          AiCreditsBadge(
            settings: provider.settings,
            onOpenSettings: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const SettingsScreen(),
              ),
            ),
          ),
        ],
        const SizedBox(height: 14),
        SizedBox(
          height: 52,
          child: FilledButton.icon(
            key: const Key('scan_photo_recipe_btn'),
            onPressed: _isScanningPhoto || _scanImages.isEmpty
                ? null
                : () => _runPhotoScan(provider, s),
            icon: _isScanningPhoto
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.auto_awesome_rounded),
            label: Text(
              _isScanningPhoto
                  ? (s.isEn ? 'Scanning...' : 'Распознаём...')
                  : (s.isEn
                      ? 'Scan recipe from photo'
                      : 'Распознать рецепт с фото'),
            ),
          ),
        ),
        if (_scanError != null) ...[
          const SizedBox(height: 14),
          Card(
            color: cs.errorContainer,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Text(
                _scanError!,
                style: TextStyle(color: cs.onErrorContainer),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Future<void> _pickScanImage(ImageSource source, AppStrings s) async {
    try {
      final picker = ImagePicker();
      final file = await picker.pickImage(
        source: source,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 82,
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      final name = file.name.toLowerCase();
      final mime = name.endsWith('.png')
          ? 'image/png'
          : (name.endsWith('.webp') ? 'image/webp' : 'image/jpeg');
      if (!mounted) return;
      setState(() {
        if (_scanImages.length < 3) {
          _scanImages.add((bytes: bytes, mimeType: mime));
        }
        _scanError = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _scanError = s.isEn
            ? 'Failed to pick photo: $e'
            : 'Не удалось выбрать фото: $e';
      });
    }
  }

  Future<void> _runPhotoScan(AppProvider provider, AppStrings s) async {
    if (!provider.settings.hasEffectiveAiAccess) {
      setState(() {
        _scanError = provider.settings.isUsingTrialAiCredits &&
                provider.settings.freeAiCreditsRemaining <= 0
            ? (s.isEn
                ? 'Free AI trial credits used up (0/${AppSettings.defaultFreeAiCredits}). Reset counter in Settings or add your own API key.'
                : 'Бесплатные AI-запросы закончились (0/${AppSettings.defaultFreeAiCredits}). Сбросьте счётчик в Настройках или добавьте свой ключ.')
            : (s.isEn
                ? 'Add an AI API key in Settings to scan recipes from photos.'
                : 'Добавьте AI API-ключ в Настройках для распознавания рецептов по фото.');
      });
      return;
    }
    setState(() {
      _isScanningPhoto = true;
      _scanError = null;
    });
    final payload = _scanImages
        .map((img) => (
              base64Data: base64Encode(img.bytes),
              mimeType: img.mimeType,
            ))
        .toList();
    final res = await provider.aiService.extractRecipeFromImages(
      images: payload,
      settings: provider.settings,
      translateToTarget: _scanTranslate,
      targetLocale: provider.settings.localeCode,
    );
    if (!mounted) return;
    if (res.recipe != null) {
      await provider.consumeFreeAiCreditIfNeeded();
      if (!mounted) return;
    }
    setState(() => _isScanningPhoto = false);
    if (res.recipe == null) {
      setState(() => _scanError = res.error);
      return;
    }
    final scanned = res.recipe!;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => RecipePreviewScreen(
          item: RecipeSearchResult(
            id: scanned.id,
            title: scanned.title,
            subtitle: scanned.description,
            sourceName: s.isEn ? 'Photo Scan' : 'Сканер фото',
            sourceUrl: '',
            estimatedMinutes:
                scanned.totalTimeMinutes > 0 ? scanned.totalTimeMinutes : null,
            prebuiltRecipe: scanned,
          ),
        ),
      ),
    );
  }
}
