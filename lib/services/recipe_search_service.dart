import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html_parser;
import 'package:http/http.dart' as http;
import 'package:uuid/uuid.dart';

import '../data/curated_search_catalog.dart';
import '../models/app_settings.dart';
import '../models/ingredient.dart';
import '../models/recipe.dart';
import '../models/recipe_step.dart';
import 'ai_service.dart';
import 'ingredient_parser.dart';
import 'recipe_importer_service.dart';
import 'unit_converter_service.dart';

/// Мультиисточниковый сервис поиска рецептов в интернете:
/// 1) Курируемая русскоязычная база ChefBook (со стеммингом словоформ)
/// 2) Собственный прокси-поисковик ChefBook (Cloudflare Worker -> 1000.menu / russianfood.com, без CORS на Web PWA)
/// 3) Прямой поиск по 1000.menu на нативных iOS/Android (без прокси)
/// 4) Русскоязычная кулинарная книга Викиучебника (ru.wikibooks.org, пространство «Рецепт:», native CORS origin=*)
/// 5) TheMealDB Public API (с нормализацией и RU -> EN словарём)
class RecipeSearchService {
  final http.Client _client;
  static const _uuid = Uuid();

  RecipeSearchService({http.Client? client})
      : _client = client ?? http.Client();

  static String? normalizeProxyBase(String? raw) {
    if (raw == null) return null;
    var trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    if (!trimmed.startsWith('http://') && !trimmed.startsWith('https://')) {
      trimmed = 'https://$trimmed';
    }
    while (trimmed.endsWith('/')) {
      trimmed = trimmed.substring(0, trimmed.length - 1);
    }
    return trimmed;
  }

  /// Проверить доступность пользовательского прокси-поисковика
  Future<({bool ok, String message})> testSearchProxy(String rawProxyUrl) async {
    final base = normalizeProxyBase(rawProxyUrl);
    if (base == null) {
      return (ok: false, message: 'Укажите URL прокси-сервера');
    }
    try {
      final resp = await _client
          .get(Uri.parse('$base/health'))
          .timeout(const Duration(seconds: 8));
      if (resp.statusCode >= 200 && resp.statusCode < 300) {
        return (ok: true, message: 'Прокси отвечает (HTTP ${resp.statusCode})');
      }
      return (ok: false, message: 'Ошибка ответа прокси: HTTP ${resp.statusCode}');
    } catch (e) {
      return (ok: false, message: 'Не удалось подключиться к прокси: $e');
    }
  }

  /// Поиск рецептов по русскому или английскому запросу (параллельно по всем доступным источникам)
  Future<List<RecipeSearchResult>> searchRecipes(
    String query, {
    String? searchProxyUrl,
    bool isWebOverride = kIsWeb,
  }) async {
    final trimmed = query.trim();

    // 1. Локальные курируемые русскоязычные техкарты (мгновенно)
    final localCurated = CuratedSearchCatalog.searchLocalCurated(trimmed);
    if (trimmed.isEmpty) {
      return localCurated;
    }

    final proxyBase = normalizeProxyBase(searchProxyUrl);

    // 2. Параллельные онлайн-источники
    final futures = <Future<List<RecipeSearchResult>>>[
      if (proxyBase != null)
        _searchViaProxy(proxyBase, trimmed)
      else if (!isWebOverride)
        _search1000MenuDirect(trimmed)
      else
        Future.value(const <RecipeSearchResult>[]),
      _searchRussianWikibooks(trimmed),
      _searchTheMealDb(trimmed),
    ];

    final batches = await Future.wait(futures);
    final proxyOrDirectRu = batches[0];
    final wikibooks = batches[1];
    final mealDb = batches[2];

    final merged = <RecipeSearchResult>[];
    final seenKeys = <String>{};

    void addUnique(Iterable<RecipeSearchResult> items) {
      for (final item in items) {
        final key =
            '${item.sourceName}|${item.title.trim().toLowerCase().replaceAll('ё', 'е')}';
        if (seenKeys.add(key)) {
          merged.add(item);
        }
      }
    }

    addUnique(localCurated);
    addUnique(proxyOrDirectRu);
    addUnique(wikibooks);
    addUnique(mealDb);

    return merged;
  }

  /// Загрузить полную техкарту для предпросмотра или добавления в книгу
  Future<({Recipe? recipe, String? error})> resolveFullRecipe(
    RecipeSearchResult item, {
    required AppSettings settings,
    required RecipeImporterService importer,
    AiService? aiService,
    bool translateToRussian = false,
    bool? translateToTargetLanguage,
    String? targetLocale,
  }) async {
    final shouldTranslate = translateToTargetLanguage ?? translateToRussian;
    final effectiveLocale = shouldTranslate
        ? AppSettings.normalizeLocaleCode(
            targetLocale ??
                (translateToTargetLanguage != null
                    ? settings.localeCode
                    : 'ru'),
          )
        : null;

    // 1. Готовый рецепт (ChefBook или TheMealDB)
    if (item.prebuiltRecipe != null) {
      Recipe resolved = item.prebuiltRecipe!;
      if (item.sourceName == 'TheMealDB' &&
          effectiveLocale != null &&
          UnitConverterService.needsTranslation(resolved, effectiveLocale) &&
          settings.hasAiKey &&
          aiService != null) {
        final translated = await aiService.translateRecipe(
          recipe: resolved,
          settings: settings,
          targetLocale: effectiveLocale,
        );
        if (translated != null) {
          resolved = translated.copyWith(isImported: true);
        }
      }
      return (recipe: resolved, error: null);
    }

    // 2. Русскоязычный Викиучебник (MediaWiki action=parse, native CORS origin=*)
    if (item.wikibooksPageTitle != null &&
        item.wikibooksPageTitle!.trim().isNotEmpty) {
      final parsed = await _fetchAndParseWikibooksPage(
        pageTitle: item.wikibooksPageTitle!,
        displayTitle: item.title,
        sourceUrl: item.sourceUrl,
        fallbackPhotoUrl: item.photoUrl,
      );
      if (parsed != null) {
        return (recipe: parsed, error: null);
      }
      return (
        recipe: null,
        error: 'Не удалось загрузить страницу рецепта из Викиучебника.',
      );
    }

    // 3. Рецепт по URL (1000.menu, russianfood.com или другой сайт из прокси-поисковика)
    if (item.sourceUrl != null && item.sourceUrl!.startsWith('http')) {
      final imported = await importer.importFromUrl(
        url: item.sourceUrl!,
        settings: settings,
        translateToTargetLanguage: shouldTranslate,
        targetLocale: effectiveLocale,
      );
      if (imported.recipe != null) {
        final r = imported.recipe!;
        final enriched = r.copyWith(
          title: r.title.trim().isEmpty ? item.title : r.title,
          photoUrl: (r.photoUrl == null || r.photoUrl!.isEmpty)
              ? item.photoUrl
              : r.photoUrl,
          sourceUrl: r.sourceUrl ?? item.sourceUrl,
          isImported: true,
        );
        return (recipe: enriched, error: null);
      }
      return (
        recipe: null,
        error: imported.error ??
            'Не удалось загрузить рецепт со страницы источника.',
      );
    }

    return (recipe: null, error: 'У этого результата нет данных для загрузки.');
  }

  /// Случайный рецепт для вдохновения шефа
  Future<RecipeSearchResult?> fetchRandomInspiration() async {
    try {
      final uri =
          Uri.parse('https://www.themealdb.com/api/json/v1/1/random.php');
      final resp = await _client.get(uri).timeout(const Duration(seconds: 10));
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body) as Map<String, dynamic>;
        final meals = data['meals'] as List<dynamic>?;
        if (meals != null && meals.isNotEmpty && meals.first is Map) {
          return _mapMealDbItem(Map<String, dynamic>.from(meals.first as Map));
        }
      }
    } catch (_) {}
    final fallback = CuratedSearchCatalog.searchLocalCurated('');
    return fallback.isNotEmpty ? fallback.first : null;
  }

  // ==================== ИСТОЧНИК A: ПРОКСИ-ПОИСКОВИК ====================

  Future<List<RecipeSearchResult>> _searchViaProxy(
    String proxyBase,
    String query,
  ) async {
    try {
      final uri = Uri.parse(
        '$proxyBase/search?q=${Uri.encodeQueryComponent(query)}&limit=12',
      );
      final resp = await _client.get(uri).timeout(const Duration(seconds: 12));
      if (resp.statusCode < 200 || resp.statusCode >= 300) return const [];
      final decoded = jsonDecode(utf8.decode(resp.bodyBytes));
      final rawList = decoded is Map
          ? (decoded['results'] as List<dynamic>? ?? const [])
          : (decoded is List ? decoded : const []);
      final results = <RecipeSearchResult>[];
      for (final raw in rawList) {
        if (raw is! Map) continue;
        final map = Map<String, dynamic>.from(raw);
        final title = map['title']?.toString().trim() ?? '';
        final sourceUrl = map['sourceUrl']?.toString().trim();
        if (title.isEmpty || sourceUrl == null || !sourceUrl.startsWith('http')) {
          continue;
        }
        results.add(
          RecipeSearchResult(
            id: map['id']?.toString().trim().isNotEmpty == true
                ? map['id'].toString().trim()
                : 'proxy_${sourceUrl.hashCode.abs()}',
            title: title,
            subtitle: map['subtitle']?.toString().trim().isNotEmpty == true
                ? map['subtitle'].toString().trim()
                : 'Рецепт из интернета',
            photoUrl: map['photoUrl']?.toString().trim(),
            sourceName: map['sourceName']?.toString().trim().isNotEmpty == true
                ? map['sourceName'].toString().trim()
                : '1000.menu',
            sourceUrl: sourceUrl,
            estimatedMinutes: map['estimatedMinutes'] is num
                ? (map['estimatedMinutes'] as num).round()
                : null,
          ),
        );
      }
      return results;
    } catch (_) {
      return const [];
    }
  }

  // ==================== ИСТОЧНИК B: ПРЯМОЙ 1000.MENU (NATIVE) ====================

  Future<List<RecipeSearchResult>> _search1000MenuDirect(String query) async {
    try {
      final uri = Uri.parse(
        'https://1000.menu/cooking/search?ms=1&str=${Uri.encodeQueryComponent(query)}',
      );
      final resp = await _client.get(
        uri,
        headers: const {
          'User-Agent':
              'Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Mobile/15E148 Safari/604.1',
          'Accept': 'text/html,application/xhtml+xml;q=0.9,*/*;q=0.8',
          'Accept-Language': 'ru-RU,ru;q=0.9',
        },
      ).timeout(const Duration(seconds: 10));
      if (resp.statusCode < 200 || resp.statusCode >= 300) return const [];
      final htmlText = utf8.decode(resp.bodyBytes, allowMalformed: true);
      return parse1000MenuSearchHtml(htmlText);
    } catch (_) {
      return const [];
    }
  }

  /// Чистый парсер карточек выдачи 1000.menu (используется на нативных платформах и в тестах)
  static List<RecipeSearchResult> parse1000MenuSearchHtml(
    String htmlContent, {
    int maxItems = 12,
  }) {
    final doc = html_parser.parse(htmlContent);
    final items = doc.querySelectorAll('.cn-item');
    final results = <RecipeSearchResult>[];
    final seenUrls = <String>{};

    for (final card in items) {
      if (results.length >= maxItems) break;

      final linkEl = card.querySelector('a[itemprop="url"]') ??
          card.querySelector('a.h5') ??
          card.querySelector('a[href^="/cooking/"]');
      final href = linkEl?.attributes['href']?.trim() ?? '';
      if (!href.startsWith('/cooking/') && !href.startsWith('https://1000.menu/cooking/')) {
        continue;
      }
      final fullUrl =
          href.startsWith('http') ? href : 'https://1000.menu$href';
      if (!seenUrls.add(fullUrl)) continue;

      final title = (card.querySelector('[itemprop="name"]')?.text ??
              linkEl?.text ??
              card.querySelector('img')?.attributes['alt'] ??
              '')
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();
      if (title.isEmpty) continue;

      final imgEl = card.querySelector('img[itemprop="image"]') ??
          card.querySelector('img');
      var photoUrl =
          imgEl?.attributes['data-src'] ?? imgEl?.attributes['src'] ?? '';
      photoUrl = photoUrl.trim();
      if (photoUrl.startsWith('//')) {
        photoUrl = 'https:$photoUrl';
      } else if (photoUrl.startsWith('/')) {
        photoUrl = 'https://1000.menu$photoUrl';
      }

      final desc = (card.querySelector('.preview-text')?.text ??
              card.querySelector('[itemprop="description"]')?.text ??
              '')
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();

      String? timeLabel;
      String? kcalLabel;
      for (final span in card.querySelectorAll('span[title]')) {
        final t = span.attributes['title']?.toLowerCase() ?? '';
        final val = span.text.replaceAll(RegExp(r'\s+'), ' ').trim();
        if (val.isEmpty) continue;
        if (t.contains('время') && timeLabel == null) {
          timeLabel = val;
        } else if (t.contains('калор') && kcalLabel == null) {
          kcalLabel = val;
        }
      }

      final minutes = timeLabel != null ? parseDurationMinutesRu(timeLabel) : null;
      final subtitleParts = <String>[
        ?kcalLabel,
        if (desc.isNotEmpty) desc,
      ];

      final cid = card.attributes['data-cid']?.trim();
      results.add(
        RecipeSearchResult(
          id: cid != null && cid.isNotEmpty
              ? '1000menu_$cid'
              : '1000menu_${fullUrl.hashCode.abs()}',
          title: title,
          subtitle: subtitleParts.isNotEmpty
              ? subtitleParts.join(' · ')
              : 'Пошаговый рецепт с 1000.menu',
          photoUrl: photoUrl.startsWith('http') ? photoUrl : null,
          sourceName: '1000.menu',
          sourceUrl: fullUrl,
          estimatedMinutes: minutes,
        ),
      );
    }

    return results;
  }

  /// Разобрать русскоязычную длительность вроде «2 ч 30 мин» или «45 мин» в минуты
  static int? parseDurationMinutesRu(String raw) {
    final text = raw.toLowerCase();
    int total = 0;
    final hMatch = RegExp(r'(\d+)\s*(?:ч|час)').firstMatch(text);
    final mMatch = RegExp(r'(\d+)\s*(?:м|мин)').firstMatch(text);
    final dMatch = RegExp(r'(\d+)\s*(?:д|дн|сут)').firstMatch(text);
    if (dMatch != null) total += (int.tryParse(dMatch.group(1)!) ?? 0) * 1440;
    if (hMatch != null) total += (int.tryParse(hMatch.group(1)!) ?? 0) * 60;
    if (mMatch != null) total += int.tryParse(mMatch.group(1)!) ?? 0;
    return total > 0 ? total : null;
  }

  // ==================== ИСТОЧНИК C: ВИКИУЧЕБНИК (RU, NATIVE CORS) ====================

  Future<List<RecipeSearchResult>> _searchRussianWikibooks(String query) async {
    try {
      final uri = Uri.parse(
        'https://ru.wikibooks.org/w/api.php'
        '?action=query&generator=search&gsrnamespace=104'
        '&gsrsearch=${Uri.encodeQueryComponent(query)}'
        '&gsrlimit=10&prop=pageimages|extracts'
        '&piprop=thumbnail&pithumbsize=420'
        '&exintro=1&explaintext=1&exchars=140'
        '&format=json&origin=*',
      );
      final resp = await _client.get(uri).timeout(const Duration(seconds: 10));
      if (resp.statusCode != 200) return const [];
      final decoded = jsonDecode(utf8.decode(resp.bodyBytes));
      if (decoded is! Map) return const [];
      final queryObj = decoded['query'];
      if (queryObj is! Map) return const [];
      final pages = queryObj['pages'];
      if (pages is! Map) return const [];

      final rawPages = pages.values
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList()
        ..sort(
          (a, b) =>
              ((a['index'] as num?) ?? 999).compareTo((b['index'] as num?) ?? 999),
        );

      final results = <RecipeSearchResult>[];
      for (final page in rawPages) {
        final rawTitle = page['title']?.toString().trim() ?? '';
        if (rawTitle.isEmpty) continue;
        final cleanTitle = rawTitle
            .replaceFirst(RegExp(r'^Рецепт:', caseSensitive: false), '')
            .trim();
        if (cleanTitle.isEmpty) continue;

        final pageId = page['pageid']?.toString() ?? cleanTitle.hashCode.toString();
        final extract = (page['extract']?.toString() ?? '')
            .replaceAll(RegExp(r'\s+'), ' ')
            .trim();
        final thumb = (page['thumbnail'] is Map)
            ? (page['thumbnail'] as Map)['source']?.toString().trim()
            : null;
        final pageUrl =
            'https://ru.wikibooks.org/wiki/${Uri.encodeComponent(rawTitle.replaceAll(' ', '_'))}';

        results.add(
          RecipeSearchResult(
            id: 'wikibooks_$pageId',
            title: cleanTitle,
            subtitle: extract.isNotEmpty
                ? extract
                : 'Рецепт из Кулинарной книги Викиучебника',
            photoUrl: thumb,
            sourceName: 'Викиучебник',
            sourceUrl: pageUrl,
            wikibooksPageTitle: rawTitle,
          ),
        );
      }
      return results;
    } catch (_) {
      return const [];
    }
  }

  Future<Recipe?> _fetchAndParseWikibooksPage({
    required String pageTitle,
    required String displayTitle,
    String? sourceUrl,
    String? fallbackPhotoUrl,
  }) async {
    try {
      final uri = Uri.parse(
        'https://ru.wikibooks.org/w/api.php'
        '?action=parse&page=${Uri.encodeQueryComponent(pageTitle)}'
        '&prop=text&format=json&origin=*',
      );
      final resp = await _client.get(uri).timeout(const Duration(seconds: 10));
      if (resp.statusCode != 200) return null;
      final decoded = jsonDecode(utf8.decode(resp.bodyBytes));
      if (decoded is! Map) return null;
      final parseObj = decoded['parse'];
      if (parseObj is! Map) return null;
      final textObj = parseObj['text'];
      final htmlContent = textObj is Map ? textObj['*']?.toString() ?? '' : '';
      if (htmlContent.trim().isEmpty) return null;

      return parseWikibooksRecipeHtml(
        htmlContent,
        title: displayTitle,
        sourceUrl: sourceUrl,
        fallbackPhotoUrl: fallbackPhotoUrl,
      );
    } catch (_) {
      return null;
    }
  }

  /// Чистый парсер HTML-страницы рецепта из ru.wikibooks.org (пространство «Рецепт:»)
  static Recipe parseWikibooksRecipeHtml(
    String htmlContent, {
    required String title,
    String? sourceUrl,
    String? fallbackPhotoUrl,
  }) {
    final now = DateTime.now().toUtc();
    final doc = html_parser.parse(htmlContent);

    // Удаляем служебные блоки MediaWiki ([править], стили, навигацию, оглавление)
    for (final junk in doc.querySelectorAll(
      'style, script, .mw-editsection, #toc, .toc, .navbox, .metadata, .reference',
    )) {
      junk.remove();
    }

    // Ищем фото рецепта
    String? photoUrl = fallbackPhotoUrl;
    if (photoUrl == null || photoUrl.isEmpty) {
      for (final img in doc.querySelectorAll('img')) {
        final src = (img.attributes['src'] ?? '').trim();
        if (src.isEmpty) continue;
        if (src.contains('OOjs') || src.contains('Icon') || src.contains('svg')) {
          continue;
        }
        photoUrl = src.startsWith('//') ? 'https:$src' : src;
        break;
      }
    }

    final root = doc.querySelector('.mw-parser-output') ?? doc.body;
    final ingredients = <Ingredient>[];
    final steps = <RecipeStep>[];
    final descriptionParts = <String>[];
    final fallbackParagraphs = <String>[];

    var section = 'intro'; // intro | ingredients | steps | notes
    var currentVariant = '';

    void collectFromElement(dom.Element el) {
      final tag = el.localName?.toLowerCase() ?? '';
      if (tag == 'h2' || tag == 'h3' || tag == 'h4' || tag == 'div' && el.classes.contains('mw-heading')) {
        final heading = el.text.replaceAll(RegExp(r'\s+'), ' ').trim();
        final lower = heading.toLowerCase();
        if (lower.contains('ингредиент') ||
            lower.contains('продукт') ||
            lower.contains('состав')) {
          section = 'ingredients';
        } else if (lower.contains('приготовлен') ||
            lower.contains('способ') ||
            lower.contains('инструкц') ||
            lower.contains('шаг') ||
            lower.contains('технологи')) {
          section = 'steps';
        } else if (lower.contains('источник') ||
            lower.contains('ссылк') ||
            lower.contains('примечан') ||
            lower.contains('см. также')) {
          section = 'notes';
        } else if (heading.isNotEmpty) {
          currentVariant = heading;
          if (section == 'notes') section = 'intro';
        }
        return;
      }

      if (section == 'notes') return;

      if (tag == 'ul' || tag == 'ol') {
        for (final li in el.children.where(
          (c) => c.localName?.toLowerCase() == 'li',
        )) {
          final text = li.text.replaceAll(RegExp(r'\s+'), ' ').trim();
          if (text.length < 2) continue;
          if (section == 'ingredients' ||
              (section == 'intro' &&
                  tag == 'ul' &&
                  RegExp(r'\d+\s*(г|кг|мл|л|шт|ст\.|ч\.|стак|ложк)', caseSensitive: false)
                      .hasMatch(text))) {
            ingredients.add(IngredientParser.parseLine(text));
          } else if (section == 'steps' || tag == 'ol') {
            steps.add(
              RecipeStep(
                id: _uuid.v4(),
                order: steps.length + 1,
                instruction: text,
                timerSeconds: IngredientParser.extractTimerSeconds(text),
              ),
            );
          } else {
            fallbackParagraphs.add(text);
          }
        }
        return;
      }

      if (tag == 'p') {
        final text = el.text.replaceAll(RegExp(r'\s+'), ' ').trim();
        if (text.length < 8) return;
        if (section == 'intro' && currentVariant.isEmpty && descriptionParts.length < 2) {
          descriptionParts.add(text);
        } else if (section == 'steps') {
          steps.add(
            RecipeStep(
              id: _uuid.v4(),
              order: steps.length + 1,
              instruction: text,
              timerSeconds: IngredientParser.extractTimerSeconds(text),
            ),
          );
        } else {
          final prefixed = currentVariant.isNotEmpty
              ? '$currentVariant: $text'
              : text;
          fallbackParagraphs.add(prefixed);
          currentVariant = '';
        }
      }
    }

    if (root != null) {
      for (final child in root.children) {
        collectFromElement(child);
      }
    }

    // Если статья историческая (без явных разделов Ингредиенты/Приготовление) —
    // превращаем содержательные абзацы в шаги приготовления, чтобы превью было полезным
    if (steps.isEmpty && fallbackParagraphs.isNotEmpty) {
      for (final p in fallbackParagraphs.take(12)) {
        steps.add(
          RecipeStep(
            id: _uuid.v4(),
            order: steps.length + 1,
            instruction: p,
            timerSeconds: IngredientParser.extractTimerSeconds(p),
          ),
        );
      }
    }

    final description = descriptionParts.isNotEmpty
        ? descriptionParts.join('\n\n')
        : 'Рецепт из Кулинарной книги Викиучебника';

    return Recipe(
      id: _uuid.v4(),
      title: title,
      description: description,
      categoryIds: const ['cat_mains'],
      photoUrl: photoUrl,
      placeholderColorIndex: title.hashCode.abs() % 6,
      prepTimeMinutes: 15,
      cookTimeMinutes: 30,
      servings: 4,
      isImported: true,
      sourceUrl: sourceUrl,
      ingredients: ingredients,
      steps: steps,
      createdAt: now,
      updatedAt: now,
    );
  }

  // ==================== ИСТОЧНИК D: THEMEALDB ====================

  Future<List<RecipeSearchResult>> _searchTheMealDb(String query) async {
    final enQuery = CuratedSearchCatalog.translateQueryToEn(query);
    // Если запрос остался на кириллице — в англоязычном TheMealDB точно ничего не найдётся
    if (RegExp(r'[а-яА-ЯёЁ]').hasMatch(enQuery)) {
      return const [];
    }

    try {
      final uri = Uri.parse(
        'https://www.themealdb.com/api/json/v1/1/search.php?s=${Uri.encodeQueryComponent(enQuery)}',
      );
      final resp = await _client.get(uri).timeout(const Duration(seconds: 10));
      if (resp.statusCode != 200) return const [];
      final data = jsonDecode(resp.body) as Map<String, dynamic>;
      final meals = data['meals'] as List<dynamic>?;
      if (meals == null) return const [];
      final results = <RecipeSearchResult>[];
      for (final rawMeal in meals.take(12)) {
        if (rawMeal is Map) {
          results.add(_mapMealDbItem(Map<String, dynamic>.from(rawMeal)));
        }
      }
      return results;
    } catch (_) {
      return const [];
    }
  }

  RecipeSearchResult _mapMealDbItem(Map<String, dynamic> meal) {
    final now = DateTime.now().toUtc();
    final title = meal['strMeal']?.toString().trim() ?? 'Recipe';
    final area = meal['strArea']?.toString().trim() ?? '';
    final category = meal['strCategory']?.toString().trim() ?? '';
    final photoUrl = meal['strMealThumb']?.toString().trim();
    final sourceUrl = meal['strSource']?.toString().trim();

    final ingredients = <Ingredient>[];
    for (var i = 1; i <= 20; i++) {
      final name = meal['strIngredient$i']?.toString().trim() ?? '';
      final measure = meal['strMeasure$i']?.toString().trim() ?? '';
      if (name.isEmpty) continue;
      ingredients.add(IngredientParser.parseNameAndMeasure(name, measure));
    }

    final rawInstructions = meal['strInstructions']?.toString().trim() ?? '';
    final rawSteps = rawInstructions
        .split(RegExp(r'\r?\n+'))
        .map((s) => s.trim())
        .where((s) => s.length > 4)
        .toList();

    final steps = <RecipeStep>[
      for (var i = 0; i < rawSteps.length; i++)
        RecipeStep(
          id: _uuid.v4(),
          order: i + 1,
          instruction: rawSteps[i].replaceFirst(
            RegExp(r'^STEP\s*\d+[:.\s]*', caseSensitive: false),
            '',
          ),
          timerSeconds: IngredientParser.extractTimerSeconds(rawSteps[i]),
        ),
    ];

    final mappedCategoryIds = _mapCategory(category);
    final recipe = Recipe(
      id: _uuid.v4(),
      title: title,
      description: [
        if (area.isNotEmpty) 'Кухня: $area',
        if (category.isNotEmpty) 'Категория: $category',
      ].join(' · '),
      categoryIds: mappedCategoryIds,
      photoUrl: photoUrl,
      placeholderColorIndex: title.hashCode.abs() % 6,
      prepTimeMinutes: 15,
      cookTimeMinutes: 25,
      servings: 4,
      isImported: true,
      sourceUrl: (sourceUrl != null && sourceUrl.startsWith('http'))
          ? sourceUrl
          : 'https://www.themealdb.com/meal/${meal['idMeal'] ?? ''}',
      ingredients: ingredients,
      steps: steps,
      createdAt: now,
      updatedAt: now,
    );

    final subtitleParts = [
      if (area.isNotEmpty) area,
      if (category.isNotEmpty) category,
      '${ingredients.length} ингр.',
    ];

    return RecipeSearchResult(
      id: 'mealdb_${meal['idMeal'] ?? _uuid.v4()}',
      title: title,
      subtitle: subtitleParts.join(' · '),
      photoUrl: photoUrl,
      sourceName: 'TheMealDB',
      sourceUrl: recipe.sourceUrl,
      estimatedMinutes: 40,
      prebuiltRecipe: recipe,
    );
  }

  List<String> _mapCategory(String mealDbCategory) {
    final lower = mealDbCategory.toLowerCase();
    if (lower.contains('dessert')) return const ['cat_desserts'];
    if (lower.contains('breakfast')) return const ['cat_breakfast'];
    if (lower.contains('starter') || lower.contains('side')) {
      return const ['cat_appetizers'];
    }
    return const ['cat_mains'];
  }

  // ==================== ГИБРИДНЫЙ ПОИСК ФОТО БЛЮД ====================

  /// Параллельный поиск фотографий готового блюда по бесплатным источникам:
  /// 1) Cloudflare Worker `/photos` (1000.menu + опционально Pexels/Unsplash), с фолбэком на `/search` или прямой 1000.menu
  /// 2) Wikimedia Commons Public API (CORS origin=*)
  /// 3) TheMealDB Public API (с RU→EN словарём)
  Future<List<DishPhotoSearchResult>> searchDishPhotos(
    String query, {
    String? searchProxyUrl,
    bool isWebOverride = kIsWeb,
  }) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return const [];

    final proxyBase = normalizeProxyBase(searchProxyUrl);
    final futures = <Future<List<DishPhotoSearchResult>>>[
      if (proxyBase != null)
        _searchPhotosViaProxy(proxyBase, trimmed)
      else if (!isWebOverride)
        _search1000MenuDirect(trimmed).then(
          (items) => items
              .where((r) => r.photoUrl != null && r.photoUrl!.startsWith('http'))
              .map(
                (r) => DishPhotoSearchResult(
                  id: r.id,
                  imageUrl: r.photoUrl!,
                  thumbnailUrl: r.photoUrl!,
                  title: r.title,
                  sourceName: r.sourceName,
                ),
              )
              .toList(),
        )
      else
        Future.value(const <DishPhotoSearchResult>[]),
      _searchWikimediaCommonsPhotos(trimmed),
      _searchTheMealDb(trimmed).then(
        (items) => items
            .where((r) => r.photoUrl != null && r.photoUrl!.startsWith('http'))
            .map(
              (r) => DishPhotoSearchResult(
                id: r.id,
                imageUrl: r.photoUrl!,
                thumbnailUrl: r.photoUrl!,
                title: r.title,
                sourceName: 'TheMealDB',
              ),
            )
            .toList(),
      ),
    ];

    final batches = await Future.wait(futures);
    final seen = <String>{};
    final results = <DishPhotoSearchResult>[];
    for (final batch in batches) {
      for (final item in batch) {
        if (results.length >= 30) break;
        final key = item.imageUrl.trim().toLowerCase();
        if (key.isEmpty || !seen.add(key)) continue;
        results.add(item);
      }
    }
    return results;
  }

  Future<List<DishPhotoSearchResult>> _searchPhotosViaProxy(
    String proxyBase,
    String query,
  ) async {
    try {
      final uri = Uri.parse(
        '$proxyBase/photos?q=${Uri.encodeQueryComponent(query)}&limit=16',
      );
      final resp = await _client.get(uri).timeout(const Duration(seconds: 12));
      if (resp.statusCode == 404) {
        // Совместимость со старым задеплоенным воркером без /photos
        final fallback = await _searchViaProxy(proxyBase, query);
        return fallback
            .where((r) => r.photoUrl != null && r.photoUrl!.startsWith('http'))
            .map(
              (r) => DishPhotoSearchResult(
                id: r.id,
                imageUrl: r.photoUrl!,
                thumbnailUrl: r.photoUrl!,
                title: r.title,
                sourceName: r.sourceName,
              ),
            )
            .toList();
      }
      if (resp.statusCode < 200 || resp.statusCode >= 300) return const [];
      final decoded = jsonDecode(utf8.decode(resp.bodyBytes));
      final rawList = decoded is Map
          ? (decoded['results'] as List<dynamic>? ?? const [])
          : (decoded is List ? decoded : const []);
      final results = <DishPhotoSearchResult>[];
      for (final raw in rawList) {
        if (raw is! Map) continue;
        final map = Map<String, dynamic>.from(raw);
        final imgUrl =
            (map['imageUrl'] ?? map['photoUrl'])?.toString().trim() ?? '';
        if (!imgUrl.startsWith('http')) continue;
        final thumbUrl = map['thumbnailUrl']?.toString().trim();
        results.add(
          DishPhotoSearchResult(
            id: map['id']?.toString().trim().isNotEmpty == true
                ? map['id'].toString().trim()
                : 'photo_${imgUrl.hashCode.abs()}',
            imageUrl: imgUrl,
            thumbnailUrl: (thumbUrl != null && thumbUrl.startsWith('http'))
                ? thumbUrl
                : imgUrl,
            title: map['title']?.toString().trim() ?? query,
            sourceName: map['sourceName']?.toString().trim().isNotEmpty == true
                ? map['sourceName'].toString().trim()
                : '1000.menu',
          ),
        );
      }
      return results;
    } catch (_) {
      return const [];
    }
  }

  Future<List<DishPhotoSearchResult>> _searchWikimediaCommonsPhotos(
    String query,
  ) async {
    try {
      final translated = CuratedSearchCatalog.translateQueryToEn(query);
      final searchTerm =
          translated.trim().isNotEmpty ? translated.trim() : query.trim();
      final uri = Uri.parse(
        'https://commons.wikimedia.org/w/api.php'
        '?action=query&generator=search&gsrnamespace=6'
        '&gsrsearch=${Uri.encodeQueryComponent(searchTerm)}'
        '&gsrlimit=14&prop=imageinfo&iiprop=url&iiurlwidth=800'
        '&format=json&origin=*',
      );
      final resp = await _client.get(uri).timeout(const Duration(seconds: 10));
      if (resp.statusCode != 200) return const [];
      final decoded = jsonDecode(utf8.decode(resp.bodyBytes));
      if (decoded is! Map) return const [];
      final queryObj = decoded['query'];
      if (queryObj is! Map) return const [];
      final pages = queryObj['pages'];
      if (pages is! Map) return const [];

      final results = <DishPhotoSearchResult>[];
      const blockedExt = ['.svg', '.tif', '.tiff', '.pdf', '.webm', '.ogg'];
      for (final rawPage in pages.values) {
        if (rawPage is! Map) continue;
        final infoList = rawPage['imageinfo'];
        if (infoList is! List || infoList.isEmpty || infoList.first is! Map) {
          continue;
        }
        final info = Map<String, dynamic>.from(infoList.first as Map);
        final fullUrl = info['url']?.toString().trim() ?? '';
        final thumbUrl = info['thumburl']?.toString().trim() ?? fullUrl;
        if (!thumbUrl.startsWith('http')) continue;
        final lowerUrl = (fullUrl.isNotEmpty ? fullUrl : thumbUrl).toLowerCase();
        if (blockedExt.any(lowerUrl.endsWith)) continue;

        final rawTitle = rawPage['title']?.toString().trim() ?? '';
        final cleanTitle = rawTitle
            .replaceFirst(RegExp(r'^File:', caseSensitive: false), '')
            .replaceFirst(RegExp(r'\.[a-z0-9]{2,5}$', caseSensitive: false), '')
            .replaceAll('_', ' ')
            .trim();
        results.add(
          DishPhotoSearchResult(
            id: 'wm_${rawPage['pageid'] ?? thumbUrl.hashCode.abs()}',
            imageUrl: thumbUrl,
            thumbnailUrl: thumbUrl,
            title: cleanTitle.isNotEmpty ? cleanTitle : query,
            sourceName: 'Wikimedia',
          ),
        );
      }
      return results;
    } catch (_) {
      return const [];
    }
  }
}

/// Результат онлайн-поиска фотографии блюда для обложки рецепта
class DishPhotoSearchResult {
  final String id;
  final String imageUrl;
  final String thumbnailUrl;
  final String title;
  final String sourceName;

  const DishPhotoSearchResult({
    required this.id,
    required this.imageUrl,
    required this.thumbnailUrl,
    required this.title,
    required this.sourceName,
  });
}
