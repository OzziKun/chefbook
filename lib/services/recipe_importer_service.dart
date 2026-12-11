import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html_parser;
import 'package:http/http.dart' as http;
import 'package:uuid/uuid.dart';

import '../models/app_settings.dart';
import '../models/ingredient.dart';
import '../models/nutrition_info.dart';
import '../models/recipe.dart';
import '../models/recipe_step.dart';
import '../utils/cp1251_decoder.dart';
import '../utils/isolate_runner.dart';
import 'ai_service.dart';
import 'ingredient_parser.dart';

/// Результат работы пайплайна импорта (с прозрачным логом шагов для UI)
class RecipeImportResult {
  final Recipe? recipe;
  final List<String> progressSteps;
  final bool usedAiFallback;
  final bool translatedToRussian;
  final bool needsAiKeyForTranslation;
  final String? error;

  const RecipeImportResult({
    this.recipe,
    this.progressSteps = const [],
    this.usedAiFallback = false,
    this.translatedToRussian = false,
    this.needsAiKeyForTranslation = false,
    this.error,
  });

  bool get isSuccess => recipe != null && error == null;
}

/// Двухуровневый сервис импорта рецептов:
/// Tier 1 (бесплатно): Schema.org JSON-LD (@graph, HowToSection) ->
///   Targeted RU/EN site parsers (eda.ru, povarenok.ru, russianfood.com, gastronom.ru,
///   allrecipes.com, bbcgoodfood.com, seriouseats.com) -> Microdata -> OpenGraph/HTML
/// Tier 2 (AI fallback): Gemini / OpenAI для нестандартных сайтов, текста и перевода на русский
class RecipeImporterService {
  final http.Client _client;
  final AiService _aiService;
  static const _uuid = Uuid();

  RecipeImporterService({
    http.Client? client,
    AiService? aiService,
  })  : _client = client ?? http.Client(),
        _aiService = aiService ?? AiService(client: client);

  /// Главный метод импорта по URL
  Future<RecipeImportResult> importFromUrl({
    required String url,
    required AppSettings settings,
    bool translateToRussian = true,
    void Function(String step)? onProgress,
  }) async {
    final stepsLog = <String>[];
    void log(String s) {
      stepsLog.add(s);
      onProgress?.call(s);
    }

    final normalizedUrl = _normalizeUrl(url);
    if (normalizedUrl == null) {
      return RecipeImportResult(
        progressSteps: stepsLog,
        error: 'Некорректная ссылка. Укажите URL, начинающийся с https://',
      );
    }

    log('Загрузка страницы...');
    final htmlContent = await fetchHtml(
      normalizedUrl,
      searchProxyUrl: settings.searchProxyUrl,
    );
    if (htmlContent == null || htmlContent.trim().isEmpty) {
      return RecipeImportResult(
        progressSteps: stepsLog,
        error:
            'Не удалось загрузить страницу (возможна защита от ботов или CORS). Попробуйте скопировать текст рецепта во вкладке «Из текста».',
      );
    }
    log('Страница успешно загружена');

    // Tier 1: Бесплатный локальный парсер в отдельном Isolate (на Android/iOS) для 60-120 FPS
    final parsed = await runOffMainThread(
      () => parseHtmlToRecipeStatic(htmlContent, sourceUrl: normalizedUrl),
    );
    Recipe? draft = parsed.recipe;
    if (parsed.method != null) {
      log('Бесплатный парсер: ${parsed.method}');
    }

    bool usedAi = false;
    bool translated = false;
    bool needsKeyForTranslation = false;

    final isIncomplete =
        draft == null || draft.ingredients.isEmpty || draft.steps.isEmpty;

    if (isIncomplete) {
      if (settings.hasAiKey) {
        log('Подключение AI-парсера (${settings.aiProvider.label})...');
        final cleanText = await runOffMainThread(
          () => _stripHtmlToCleanText(htmlContent),
        );
        final aiDraft = await _aiService.extractOrTranslateRecipe(
          rawContent: cleanText,
          settings: settings,
          sourceUrl: normalizedUrl,
          photoUrl: draft?.photoUrl,
          translateToRussian: translateToRussian,
        );
        if (aiDraft != null) {
          draft = aiDraft.copyWith(isImported: true);
          usedAi = true;
          translated = translateToRussian;
          log('AI успешно извлёк техкарту');
        }
      } else {
        log('Локальный парсер не нашёл полную разметку (AI-ключ не задан)');
      }
    } else if (translateToRussian && !_looksRussian(draft)) {
      if (settings.hasAiKey) {
        log('Перевод рецепта на русский через ${settings.aiProvider.label}...');
        final translatedDraft = await _aiService.translateRecipeToRussian(
          recipe: draft,
          settings: settings,
        );
        if (translatedDraft != null) {
          draft = translatedDraft.copyWith(isImported: true);
          usedAi = true;
          translated = true;
          log('Перевод на русский выполнен');
        }
      } else {
        needsKeyForTranslation = true;
        log(
          'Рецепт на иностранном языке (добавьте AI-ключ в Настройках для автоперевода)',
        );
      }
    }

    if (draft == null) {
      return RecipeImportResult(
        progressSteps: stepsLog,
        error:
            'На странице не найдена структура рецепта. Добавьте бесплатный Gemini API ключ в Настройках или вставьте текст рецепта вручную.',
      );
    }

    return RecipeImportResult(
      recipe: draft.copyWith(isImported: true),
      progressSteps: stepsLog,
      usedAiFallback: usedAi,
      translatedToRussian: translated,
      needsAiKeyForTranslation: needsKeyForTranslation,
    );
  }

  /// Импорт из произвольного вставленного текста (работает 100% на Android и Web без CORS)
  Future<RecipeImportResult> importFromRawText({
    required String rawText,
    required AppSettings settings,
    bool translateToRussian = true,
    void Function(String step)? onProgress,
  }) async {
    final stepsLog = <String>[];
    void log(String s) {
      stepsLog.add(s);
      onProgress?.call(s);
    }

    final trimmed = rawText.trim();
    if (trimmed.isEmpty) {
      return const RecipeImportResult(error: 'Вставьте текст рецепта');
    }

    if (settings.hasAiKey) {
      log('Разбор текста через ${settings.aiProvider.label}...');
      final aiRecipe = await _aiService.extractOrTranslateRecipe(
        rawContent: trimmed,
        settings: settings,
        translateToRussian: translateToRussian,
      );
      if (aiRecipe != null) {
        log('AI структурировал ингредиенты и шаги');
        return RecipeImportResult(
          recipe: aiRecipe.copyWith(isImported: true),
          progressSteps: stepsLog,
          usedAiFallback: true,
          translatedToRussian: translateToRussian,
        );
      }
    }

    log('Локальный эвристический разбор текста...');
    final localRecipe = parsePlainTextToRecipe(trimmed);
    return RecipeImportResult(
      recipe: localRecipe,
      progressSteps: stepsLog,
      needsAiKeyForTranslation:
          translateToRussian && !settings.hasAiKey && !_looksRussian(localRecipe),
    );
  }

  /// Кроссплатформенная загрузка HTML (Android/iOS — напрямую, Web — через свой прокси или CORS-фолбэк)
  /// с автодекодированием UTF-8 и Windows-1251 (povarenok.ru, russianfood.com).
  Future<String?> fetchHtml(
    String url, {
    String? searchProxyUrl,
    bool isWebOverride = kIsWeb,
  }) async {
    const headers = {
      'Accept': 'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
      'Accept-Language': 'ru-RU,ru;q=0.9,en-US;q=0.8,en;q=0.7',
    };

    final cleanProxy = _normalizeProxyBase(searchProxyUrl);
    final encoded = Uri.encodeComponent(url);

    // 0. Если на Web задан свой прокси-поисковик ChefBook — используем его сразу (без задержки на CORS-ошибку)
    if (isWebOverride && cleanProxy != null) {
      final viaProxy = await _tryFetchSingle('$cleanProxy/fetch?url=$encoded');
      if (viaProxy != null) return viaProxy;
    }

    // 1. Прямая попытка
    try {
      final resp = await _client
          .get(Uri.parse(url), headers: headers)
          .timeout(const Duration(seconds: 12));
      if (resp.statusCode >= 200 &&
          resp.statusCode < 300 &&
          resp.bodyBytes.isNotEmpty) {
        return _decodeBody(resp);
      }
    } catch (_) {
      // На Web ожидаем CORS ClientException -> идём в прокси
    }

    // 1b. На нативных платформах — фолбэк через свой прокси, если прямой запрос не удался
    if (!isWebOverride && cleanProxy != null) {
      final viaProxy = await _tryFetchSingle('$cleanProxy/fetch?url=$encoded');
      if (viaProxy != null) return viaProxy;
    }

    // 2. Публичная CORS-прокси цепочка (фолбэк на Flutter Web)
    if (isWebOverride) {
      final proxies = [
        'https://api.allorigins.win/raw?url=$encoded',
        'https://corsproxy.io/?$encoded',
      ];
      for (final proxyUrl in proxies) {
        final viaPublic = await _tryFetchSingle(proxyUrl);
        if (viaPublic != null) return viaPublic;
      }
    }

    return null;
  }

  Future<String?> _tryFetchSingle(String targetUrl) async {
    try {
      final resp = await _client
          .get(Uri.parse(targetUrl))
          .timeout(const Duration(seconds: 12));
      if (resp.statusCode >= 200 &&
          resp.statusCode < 300 &&
          resp.bodyBytes.isNotEmpty) {
        return _decodeBody(resp);
      }
    } catch (_) {}
    return null;
  }

  static String? _normalizeProxyBase(String? raw) {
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

  /// Публичный чистый парсер HTML (удобен для модульного тестирования!)
  ({Recipe? recipe, String? method}) parseHtmlToRecipe(
    String htmlContent, {
    String? sourceUrl,
  }) =>
      parseHtmlToRecipeStatic(htmlContent, sourceUrl: sourceUrl);

  /// Статический isolate-безопасный парсер HTML (без захвата экземпляра сервиса)
  static ({Recipe? recipe, String? method}) parseHtmlToRecipeStatic(
    String htmlContent, {
    String? sourceUrl,
  }) {
    final document = html_parser.parse(htmlContent);

    // Tier 1a: JSON-LD Schema.org Recipe
    final jsonLdRecipe = _extractJsonLdRecipe(document, sourceUrl: sourceUrl);
    if (jsonLdRecipe != null &&
        (jsonLdRecipe.ingredients.isNotEmpty || jsonLdRecipe.steps.isNotEmpty)) {
      return (recipe: jsonLdRecipe, method: 'Schema.org JSON-LD');
    }

    // Tier 1b: Targeted RU & EN culinary site selectors
    final siteMatch = _extractSiteSpecific(document, sourceUrl: sourceUrl);
    if (siteMatch.recipe != null) {
      return siteMatch;
    }

    // Tier 1c: Microdata + OpenGraph + generic HTML heuristics
    final microRecipe =
        _extractMicrodataOrHeuristic(document, sourceUrl: sourceUrl);
    if (microRecipe != null) {
      return (recipe: microRecipe, method: 'Microdata / HTML эвристика');
    }

    if (jsonLdRecipe != null) {
      return (recipe: jsonLdRecipe, method: 'Schema.org JSON-LD');
    }

    return (recipe: null, method: null);
  }

  /// Эвристический парсер обычного текста рецепта (без сети и без AI)
  Recipe parsePlainTextToRecipe(String text) {
    final now = DateTime.now().toUtc();
    final lines = text
        .split(RegExp(r'\r?\n'))
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();

    final title = lines.isNotEmpty ? lines.first : 'Новый рецепт';
    final ingredients = <Ingredient>[];
    final steps = <RecipeStep>[];

    var mode = 'auto';
    for (var i = 1; i < lines.length; i++) {
      final line = lines[i];
      final lower = line.toLowerCase();
      if (RegExp(r'^(ингредиенты|состав|продукты|ingredients)\s*:?$')
          .hasMatch(lower)) {
        mode = 'ingredients';
        continue;
      }
      if (RegExp(
        r'^(приготовление|инструкция|шаги|способ приготовления|directions|instructions|steps)\s*:?$',
      ).hasMatch(lower)) {
        mode = 'steps';
        continue;
      }

      if (mode == 'ingredients') {
        ingredients.add(IngredientParser.parseLine(line));
      } else if (mode == 'steps') {
        final cleanedStep =
            line.replaceFirst(RegExp(r'^\d+[\.\)]\s*'), '').trim();
        steps.add(
          RecipeStep(
            id: _uuid.v4(),
            order: steps.length + 1,
            instruction: cleanedStep,
            timerSeconds: IngredientParser.extractTimerSeconds(cleanedStep),
          ),
        );
      } else {
        final looksLikeIng = line.length < 75 &&
            RegExp(
              r'\d+\s*(г|гр|кг|мл|л|шт|ст\.?л|ч\.?л|tbsp|tsp|cup|oz|g|ml)',
              caseSensitive: false,
            ).hasMatch(line);
        if (looksLikeIng) {
          ingredients.add(IngredientParser.parseLine(line));
        } else {
          final cleanedStep =
              line.replaceFirst(RegExp(r'^\d+[\.\)]\s*'), '').trim();
          steps.add(
            RecipeStep(
              id: _uuid.v4(),
              order: steps.length + 1,
              instruction: cleanedStep,
              timerSeconds: IngredientParser.extractTimerSeconds(cleanedStep),
            ),
          );
        }
      }
    }

    return Recipe(
      id: _uuid.v4(),
      title: title,
      placeholderColorIndex: title.hashCode.abs() % 6,
      servings: 4,
      isImported: true,
      ingredients: ingredients,
      steps: steps,
      createdAt: now,
      updatedAt: now,
    );
  }

  // ==================== TARGETED SITE-SPECIFIC EXTRACTORS ====================

  static ({Recipe? recipe, String? method}) _extractSiteSpecific(
    dom.Document doc, {
    String? sourceUrl,
  }) {
    final host =
        (Uri.tryParse(sourceUrl ?? '')?.host ?? '').toLowerCase();

    if (host.contains('povarenok.ru')) {
      final r = _extractBySelectors(
        doc,
        sourceUrl: sourceUrl,
        titleSelectors: ['h1', '.article-title'],
        ingredientSelectors: [
          'li[itemprop="recipeIngredient"]',
          '.ingredients-bl li',
          '.ingredients-bl p',
        ],
        stepSelectors: [
          'li.cooking-bl p',
          '.cooking-bl div',
          'div[itemprop="recipeInstructions"] p',
        ],
      );
      if (r != null) return (recipe: r, method: 'Povarenok.ru');
    }

    if (host.contains('russianfood.com')) {
      final r = _extractRussianFood(doc, sourceUrl: sourceUrl);
      if (r != null) return (recipe: r, method: 'RussianFood.com');
    }

    if (host.contains('eda.ru')) {
      final r = _extractBySelectors(
        doc,
        sourceUrl: sourceUrl,
        titleSelectors: ['h1'],
        ingredientSelectors: [
          '[itemprop="recipeIngredient"]',
          '[data-testid="ingredient-item"]',
          'div[class*="ingredient"] span',
        ],
        stepSelectors: [
          '[itemprop="recipeInstructions"] span',
          '[itemprop="recipeInstructions"] p',
          '[data-testid="instruction-step"]',
        ],
      );
      if (r != null) return (recipe: r, method: 'Eda.ru');
    }

    if (host.contains('gastronom.ru')) {
      final r = _extractBySelectors(
        doc,
        sourceUrl: sourceUrl,
        titleSelectors: ['h1', '.recipe__title'],
        ingredientSelectors: [
          '[itemprop="recipeIngredient"]',
          '.recipe__ingredient',
          '.ingredients-list li',
        ],
        stepSelectors: [
          '[itemprop="recipeInstructions"] .recipe__step-text',
          '.recipe__step',
          '.step-text',
        ],
      );
      if (r != null) return (recipe: r, method: 'Gastronom.ru');
    }

    if (host.contains('allrecipes.com')) {
      final r = _extractBySelectors(
        doc,
        sourceUrl: sourceUrl,
        titleSelectors: ['h1', '.article-heading'],
        ingredientSelectors: [
          '.mntl-structured-ingredients__list-item',
          '.mm-recipes-structured-ingredients__list-item',
          'li[data-ingredient]',
        ],
        stepSelectors: [
          '.mntl-sc-block-group--LI p',
          '.mm-recipes-steps__content li p',
          '.recipe__steps li',
        ],
      );
      if (r != null) return (recipe: r, method: 'Allrecipes.com');
    }

    if (host.contains('bbcgoodfood.com')) {
      final r = _extractBySelectors(
        doc,
        sourceUrl: sourceUrl,
        titleSelectors: ['h1', '.heading-1'],
        ingredientSelectors: [
          '.recipe__ingredients li',
          '.ingredients-list__item',
        ],
        stepSelectors: [
          '.recipe__method-steps li p',
          '.recipe__method-steps li',
          '.method-steps__list-item p',
        ],
      );
      if (r != null) return (recipe: r, method: 'BBC Good Food');
    }

    if (host.contains('seriouseats.com')) {
      final r = _extractBySelectors(
        doc,
        sourceUrl: sourceUrl,
        titleSelectors: ['h1', '.heading__title'],
        ingredientSelectors: [
          '.structured-ingredients__list-item',
          '.mntl-structured-ingredients__list-item',
          '.ingredient',
        ],
        stepSelectors: [
          '.mntl-sc-block-group--LI p',
          '.structured-project__steps li p',
          '.recipe-procedure-text',
        ],
      );
      if (r != null) return (recipe: r, method: 'Serious Eats');
    }

    return (recipe: null, method: null);
  }

  static Recipe? _extractRussianFood(dom.Document doc, {String? sourceUrl}) {
    final now = DateTime.now().toUtc();
    final title = _firstText(doc, ['h1.title', 'h1']) ??
        _metaContent(doc, 'og:title');
    if (title == null || title.isEmpty) return null;

    final ingredients = <Ingredient>[];
    final rows = doc.querySelectorAll('table.ingr tr, .ingr_tr_0, .ingr_tr_1');
    for (final row in rows) {
      final text = _cleanHtmlText(row.text);
      if (text == null || text.isEmpty) continue;
      if (text.toLowerCase().startsWith('продукт')) continue;
      ingredients.add(IngredientParser.parseLine(text));
    }

    final steps = <RecipeStep>[];
    final stepNodes = doc.querySelectorAll('.step_n p, .how p, div.step_n');
    final seenSteps = <String>{};
    for (final node in stepNodes) {
      final text = _cleanHtmlText(node.text);
      if (text != null && text.length > 5 && seenSteps.add(text)) {
        steps.add(
          RecipeStep(
            id: _uuid.v4(),
            order: steps.length + 1,
            instruction: text,
            timerSeconds: IngredientParser.extractTimerSeconds(text),
          ),
        );
      }
    }

    if (ingredients.isEmpty && steps.isEmpty) return null;

    return Recipe(
      id: _uuid.v4(),
      title: title,
      description: _metaContent(doc, 'og:description') ?? '',
      photoUrl: _metaContent(doc, 'og:image'),
      placeholderColorIndex: title.hashCode.abs() % 6,
      servings: 4,
      isImported: true,
      sourceUrl: sourceUrl,
      ingredients: ingredients,
      steps: steps,
      createdAt: now,
      updatedAt: now,
    );
  }

  static Recipe? _extractBySelectors(
    dom.Document doc, {
    String? sourceUrl,
    required List<String> titleSelectors,
    required List<String> ingredientSelectors,
    required List<String> stepSelectors,
  }) {
    final now = DateTime.now().toUtc();
    final title =
        _firstText(doc, titleSelectors) ?? _metaContent(doc, 'og:title');
    if (title == null || title.isEmpty) return null;

    final ingredients = <Ingredient>[];
    for (final sel in ingredientSelectors) {
      final nodes = doc.querySelectorAll(sel);
      if (nodes.isEmpty) continue;
      for (final node in nodes) {
        final line = _cleanHtmlText(node.text);
        if (line != null && line.isNotEmpty) {
          ingredients.add(IngredientParser.parseLine(line));
        }
      }
      if (ingredients.isNotEmpty) break;
    }

    final steps = <RecipeStep>[];
    final seen = <String>{};
    for (final sel in stepSelectors) {
      final nodes = doc.querySelectorAll(sel);
      if (nodes.isEmpty) continue;
      for (final node in nodes) {
        final line = _cleanHtmlText(node.text);
        if (line != null && line.length > 4 && seen.add(line)) {
          steps.add(
            RecipeStep(
              id: _uuid.v4(),
              order: steps.length + 1,
              instruction: line,
              timerSeconds: IngredientParser.extractTimerSeconds(line),
            ),
          );
        }
      }
      if (steps.isNotEmpty) break;
    }

    if (ingredients.isEmpty && steps.isEmpty) return null;

    return Recipe(
      id: _uuid.v4(),
      title: title,
      description: _metaContent(doc, 'og:description') ?? '',
      photoUrl: _metaContent(doc, 'og:image'),
      placeholderColorIndex: title.hashCode.abs() % 6,
      servings: 4,
      isImported: true,
      sourceUrl: sourceUrl,
      ingredients: ingredients,
      steps: steps,
      createdAt: now,
      updatedAt: now,
    );
  }

  static String? _firstText(dom.Document doc, List<String> selectors) {
    for (final sel in selectors) {
      final raw = doc.querySelector(sel)?.text;
      if (raw != null) {
        final cleaned = _cleanHtmlText(raw);
        if (cleaned != null && cleaned.isNotEmpty) return cleaned;
      }
    }
    return null;
  }

  // ==================== JSON-LD & MICRODATA EXTRACTORS ====================

  static Recipe? _extractJsonLdRecipe(dom.Document doc, {String? sourceUrl}) {
    final scripts = doc.querySelectorAll('script[type="application/ld+json"]');
    for (final script in scripts) {
      final raw = script.text.trim();
      if (raw.isEmpty) continue;
      try {
        final decoded = jsonDecode(raw);
        final recipeMap = _findRecipeNode(decoded);
        if (recipeMap != null) {
          return _mapJsonLdToRecipe(recipeMap, doc, sourceUrl: sourceUrl);
        }
      } catch (_) {
        try {
          final sanitized = raw.replaceAll(RegExp(r'[\x00-\x1F]+'), ' ');
          final decoded = jsonDecode(sanitized);
          final recipeMap = _findRecipeNode(decoded);
          if (recipeMap != null) {
            return _mapJsonLdToRecipe(recipeMap, doc, sourceUrl: sourceUrl);
          }
        } catch (_) {}
      }
    }
    return null;
  }

  static Map<String, dynamic>? _findRecipeNode(dynamic node) {
    if (node is Map) {
      final map = Map<String, dynamic>.from(node);
      if (_isRecipeType(map['@type'])) {
        return map;
      }
      if (map['@graph'] is List) {
        final found = _findRecipeNode(map['@graph']);
        if (found != null) return found;
      }
      if (map['mainEntity'] != null) {
        final found = _findRecipeNode(map['mainEntity']);
        if (found != null) return found;
      }
    } else if (node is List) {
      for (final item in node) {
        final found = _findRecipeNode(item);
        if (found != null) return found;
      }
    }
    return null;
  }

  static bool _isRecipeType(dynamic typeField) {
    if (typeField is String) {
      return typeField.toLowerCase() == 'recipe' ||
          typeField.toLowerCase().endsWith('/recipe');
    }
    if (typeField is List) {
      return typeField.any((e) => _isRecipeType(e));
    }
    return false;
  }

  static Recipe _mapJsonLdToRecipe(
    Map<String, dynamic> data,
    dom.Document doc, {
    String? sourceUrl,
  }) {
    final now = DateTime.now().toUtc();
    final title = _cleanHtmlText(data['name']?.toString() ?? '') ??
        _metaContent(doc, 'og:title') ??
        'Импортированный рецепт';
    final description =
        _cleanHtmlText(data['description']?.toString() ?? '') ??
            _metaContent(doc, 'og:description') ??
            '';
    final photoUrl =
        _extractImageUrl(data['image']) ?? _metaContent(doc, 'og:image');

    final prepMin =
        IngredientParser.parseIsoDurationMinutes(data['prepTime']?.toString());
    var cookMin =
        IngredientParser.parseIsoDurationMinutes(data['cookTime']?.toString());
    final totalMin =
        IngredientParser.parseIsoDurationMinutes(data['totalTime']?.toString());
    if (prepMin == 0 && cookMin == 0 && totalMin > 0) {
      cookMin = totalMin;
    }

    final servings = _extractServings(data['recipeYield']);

    final rawIngredients = data['recipeIngredient'];
    final ingredients = <Ingredient>[];
    if (rawIngredients is List) {
      for (final item in rawIngredients) {
        final line = _cleanHtmlText(item?.toString() ?? '');
        if (line != null && line.isNotEmpty) {
          ingredients.add(IngredientParser.parseLine(line));
        }
      }
    }

    final steps = _extractInstructions(data['recipeInstructions']);
    final nutrition = _extractSchemaNutrition(data['nutrition'], servings);

    return Recipe(
      id: _uuid.v4(),
      title: title,
      description: description,
      photoUrl: photoUrl,
      placeholderColorIndex: title.hashCode.abs() % 6,
      prepTimeMinutes: prepMin,
      cookTimeMinutes: cookMin,
      servings: servings,
      isImported: true,
      sourceUrl: sourceUrl,
      ingredients: ingredients,
      steps: steps,
      manualNutritionOverride: nutrition,
      createdAt: now,
      updatedAt: now,
    );
  }

  static List<RecipeStep> _extractInstructions(dynamic raw) {
    final texts = <String>[];

    void collect(dynamic node) {
      if (node == null) return;
      if (node is String) {
        final cleaned = _cleanHtmlText(node);
        if (cleaned != null && cleaned.isNotEmpty) {
          final split = cleaned
              .split(RegExp(r'\r?\n+'))
              .map((s) => s.trim())
              .where((s) => s.length > 3);
          texts.addAll(split);
        }
      } else if (node is List) {
        for (final item in node) {
          collect(item);
        }
      } else if (node is Map) {
        final map = Map<String, dynamic>.from(node);
        final type = map['@type']?.toString().toLowerCase() ?? '';
        if (type == 'howtosection' || map['itemListElement'] != null) {
          collect(map['itemListElement']);
        } else {
          final text = map['text'] ?? map['name'];
          if (text != null) {
            final cleaned = _cleanHtmlText(text.toString());
            if (cleaned != null && cleaned.isNotEmpty) {
              texts.add(cleaned);
            }
          }
        }
      }
    }

    collect(raw);

    return [
      for (var i = 0; i < texts.length; i++)
        RecipeStep(
          id: _uuid.v4(),
          order: i + 1,
          instruction: texts[i],
          timerSeconds: IngredientParser.extractTimerSeconds(texts[i]),
        ),
    ];
  }

  static Recipe? _extractMicrodataOrHeuristic(
    dom.Document doc, {
    String? sourceUrl,
  }) {
    final now = DateTime.now().toUtc();
    final title = doc.querySelector('[itemprop="name"]')?.text.trim() ??
        _metaContent(doc, 'og:title') ??
        doc.querySelector('h1')?.text.trim();
    if (title == null || title.isEmpty) return null;

    final description = _metaContent(doc, 'og:description') ?? '';
    final photoUrl = _metaContent(doc, 'og:image');

    final ingEls = doc.querySelectorAll(
      '[itemprop="recipeIngredient"], [itemprop="ingredients"]',
    );
    final ingredients = ingEls
        .map((e) => _cleanHtmlText(e.text))
        .whereType<String>()
        .where((s) => s.isNotEmpty)
        .map((line) => IngredientParser.parseLine(line))
        .toList();

    final stepEls = doc.querySelectorAll(
      '[itemprop="recipeInstructions"] li, [itemprop="recipeInstructions"] p',
    );
    final steps = <RecipeStep>[];
    for (final el in stepEls) {
      final text = _cleanHtmlText(el.text);
      if (text != null && text.length > 4) {
        steps.add(
          RecipeStep(
            id: _uuid.v4(),
            order: steps.length + 1,
            instruction: text,
            timerSeconds: IngredientParser.extractTimerSeconds(text),
          ),
        );
      }
    }

    if (ingredients.isEmpty) {
      final headings = doc.querySelectorAll('h2, h3, h4');
      for (final h in headings) {
        final ht = h.text.toLowerCase();
        if (RegExp(r'ингредиент|состав|ingredients').hasMatch(ht)) {
          final nextList = _findNextList(h);
          if (nextList != null) {
            for (final li in nextList.querySelectorAll('li')) {
              final line = _cleanHtmlText(li.text);
              if (line != null && line.isNotEmpty) {
                ingredients.add(IngredientParser.parseLine(line));
              }
            }
            break;
          }
        }
      }
    }

    if (steps.isEmpty) {
      final headings = doc.querySelectorAll('h2, h3, h4');
      for (final h in headings) {
        final ht = h.text.toLowerCase();
        if (RegExp(r'приготовлен|инструкц|шаги|directions|instructions|method')
            .hasMatch(ht)) {
          final nextList = _findNextList(h);
          if (nextList != null) {
            for (final li in nextList.querySelectorAll('li')) {
              final line = _cleanHtmlText(li.text);
              if (line != null && line.length > 4) {
                steps.add(
                  RecipeStep(
                    id: _uuid.v4(),
                    order: steps.length + 1,
                    instruction: line,
                    timerSeconds: IngredientParser.extractTimerSeconds(line),
                  ),
                );
              }
            }
            break;
          }
        }
      }
    }

    if (ingredients.isEmpty && steps.isEmpty) return null;

    return Recipe(
      id: _uuid.v4(),
      title: title,
      description: description,
      photoUrl: photoUrl,
      placeholderColorIndex: title.hashCode.abs() % 6,
      servings: 4,
      isImported: true,
      sourceUrl: sourceUrl,
      ingredients: ingredients,
      steps: steps,
      createdAt: now,
      updatedAt: now,
    );
  }

  static dom.Element? _findNextList(dom.Element heading) {
    var sibling = heading.nextElementSibling;
    var depth = 0;
    while (sibling != null && depth < 4) {
      if (sibling.localName == 'ul' || sibling.localName == 'ol') {
        return sibling;
      }
      final nested = sibling.querySelector('ul, ol');
      if (nested != null) return nested;
      sibling = sibling.nextElementSibling;
      depth++;
    }
    return null;
  }

  static String? _extractImageUrl(dynamic imageField) {
    if (imageField == null) return null;
    if (imageField is String && imageField.startsWith('http')) {
      return imageField;
    }
    if (imageField is Map) {
      final url = imageField['url']?.toString();
      if (url != null && url.startsWith('http')) return url;
    }
    if (imageField is List && imageField.isNotEmpty) {
      for (final item in imageField) {
        final extracted = _extractImageUrl(item);
        if (extracted != null) return extracted;
      }
    }
    return null;
  }

  static int _extractServings(dynamic yieldField) {
    if (yieldField == null) return 4;
    if (yieldField is num) return yieldField.toInt().clamp(1, 200);
    if (yieldField is List && yieldField.isNotEmpty) {
      return _extractServings(yieldField.first);
    }
    final match = RegExp(r'(\d+)').firstMatch(yieldField.toString());
    return (int.tryParse(match?.group(1) ?? '') ?? 4).clamp(1, 200);
  }

  static NutritionInfo? _extractSchemaNutrition(dynamic raw, int servings) {
    if (raw is! Map) return null;
    double parseNum(dynamic v) {
      if (v == null) return 0;
      final m = RegExp(r'(\d+(?:[.,]\d+)?)').firstMatch(v.toString());
      return double.tryParse((m?.group(1) ?? '0').replaceAll(',', '.')) ?? 0;
    }

    final kcal = parseNum(raw['calories']);
    final prot = parseNum(raw['proteinContent']);
    final fat = parseNum(raw['fatContent']);
    final carbs = parseNum(raw['carbohydrateContent']);
    if (kcal <= 0 && prot <= 0 && fat <= 0 && carbs <= 0) return null;
    return null;
  }

  static String? _metaContent(dom.Document doc, String property) {
    return doc
        .querySelector('meta[property="$property"], meta[name="$property"]')
        ?.attributes['content']
        ?.trim();
  }

  static String? _cleanHtmlText(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    final parsed = html_parser.parseFragment(trimmed).text ?? trimmed;
    return parsed.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  static String _stripHtmlToCleanText(String html) {
    final doc = html_parser.parse(html);
    for (final tag in [
      'script',
      'style',
      'svg',
      'nav',
      'footer',
      'header',
      'noscript',
    ]) {
      for (final el in doc.querySelectorAll(tag)) {
        el.remove();
      }
    }
    final text = doc.body?.text ?? html;
    return text.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  bool _looksRussian(Recipe recipe) {
    final sample =
        '${recipe.title} ${recipe.ingredients.take(4).map((e) => e.name).join(' ')}';
    final letters = RegExp(r'[a-zA-Zа-яА-ЯёЁ]').allMatches(sample).length;
    if (letters == 0) return true;
    final cyrillic = RegExp(r'[а-яА-ЯёЁ]').allMatches(sample).length;
    return (cyrillic / letters) >= 0.3;
  }

  String? _normalizeUrl(String raw) {
    var trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    if (!trimmed.startsWith('http://') && !trimmed.startsWith('https://')) {
      trimmed = 'https://$trimmed';
    }
    final uri = Uri.tryParse(trimmed);
    if (uri == null || !uri.hasAuthority) return null;
    return uri.toString();
  }

  String _decodeBody(http.Response resp) {
    return Cp1251Decoder.decodeHtmlBytes(
      resp.bodyBytes,
      contentTypeHeader: resp.headers['content-type'],
    );
  }
}
