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
import '../utils/viral_share_codec.dart';
import 'ai_service.dart';
import 'ingredient_parser.dart';
import 'unit_converter_service.dart';

/// Результат работы пайплайна импорта (с прозрачным логом шагов для UI)
class RecipeImportResult {
  final Recipe? recipe;
  final List<String> progressSteps;
  final bool usedAiFallback;
  final bool translatedToRussian;
  final String? translatedToLocale;
  final bool needsAiKeyForTranslation;
  final String? error;

  const RecipeImportResult({
    this.recipe,
    this.progressSteps = const [],
    this.usedAiFallback = false,
    this.translatedToRussian = false,
    this.translatedToLocale,
    this.needsAiKeyForTranslation = false,
    this.error,
  });

  bool get isSuccess => recipe != null && error == null;
  bool get isTranslated => translatedToRussian || translatedToLocale != null;
}

/// Двухуровневый сервис импорта рецептов:
/// Tier 1 (бесплатно): Schema.org JSON-LD (@graph, HowToSection) ->
///   Targeted RU/EN site parsers (eda.ru, povarenok.ru, russianfood.com, gastronom.ru,
///   allrecipes.com, bbcgoodfood.com, seriouseats.com) -> Microdata -> OpenGraph/HTML
/// Tier 2 (AI fallback): Gemini / OpenAI для нестандартных сайтов, текста и перевода
class RecipeImporterService {
  final http.Client _client;
  final AiService _aiService;
  static const _uuid = Uuid();

  RecipeImporterService({
    http.Client? client,
    AiService? aiService,
  })  : _client = client ?? http.Client(),
        _aiService = aiService ?? AiService(client: client);

  /// Безопасный запуск парсинга HTML в отдельном изоляте без захвата `this` или коллбэков UI.
  static Future<({Recipe? recipe, String? method})> _parseHtmlOffMainThread(
    String htmlContent,
    String? sourceUrl,
  ) async {
    try {
      return await runOffMainThread(
        () => parseHtmlToRecipeStatic(htmlContent, sourceUrl: sourceUrl),
      );
    } catch (_) {
      return parseHtmlToRecipeStatic(htmlContent, sourceUrl: sourceUrl);
    }
  }

  /// Безопасное извлечение чистого текста из HTML в отдельном изоляте без захвата `this`.
  static Future<String> _stripHtmlOffMainThread(String htmlContent) async {
    try {
      return await runOffMainThread(() => _stripHtmlToCleanText(htmlContent));
    } catch (_) {
      return _stripHtmlToCleanText(htmlContent);
    }
  }

  /// Главный метод импорта по URL
  Future<RecipeImportResult> importFromUrl({
    required String url,
    required AppSettings settings,
    bool translateToRussian = false,
    bool? translateToTargetLanguage,
    String? targetLocale,
    void Function(String step)? onProgress,
  }) async {
    final stepsLog = <String>[];
    void log(String s) {
      stepsLog.add(s);
      onProgress?.call(s);
    }

    final shouldTranslate = translateToTargetLanguage ?? translateToRussian;
    final effectiveLocale = shouldTranslate
        ? AppSettings.normalizeLocaleCode(
            targetLocale ??
                (translateToTargetLanguage != null
                    ? settings.localeCode
                    : 'ru'),
          )
        : null;

    try {
      // 0. Мгновенный импорт живой ссылки ChefBook («ИЗИ, лови!» `/r/#r=...`)
      final viralCard = ViralShareCodec.tryDecode(url);
      if (viralCard != null) {
        log('Импортирована живая карточка ChefBook');
        return RecipeImportResult(
          recipe: viralCard.recipe,
          progressSteps: stepsLog,
        );
      }

      final normalizedUrl = _normalizeUrl(url);
      if (normalizedUrl == null) {
        return RecipeImportResult(
          progressSteps: stepsLog,
          error: 'Некорректная ссылка. Укажите URL, начинающийся с https://',
        );
      }

      // 0b. Соцсети (TikTok / Instagram Reels / YouTube Shorts / Pinterest)
      if (isSocialVideoUrl(normalizedUrl)) {
        log('Извлечение описания из соцсети / видео...');
        final social = await extractSocialVideoContent(
          normalizedUrl,
          searchProxyUrl: settings.searchProxyUrl,
        );
        final rawTitle = social.title.trim();
        final rawCaption = social.caption.trim();
        final cleanTitle = isSocialPlaceholderText(rawTitle) ? '' : rawTitle;
        final cleanCaption = isSocialPlaceholderText(rawCaption)
            ? ''
            : stripTrailingHashtagLines(rawCaption);

        if (cleanCaption.isEmpty) {
          return RecipeImportResult(
            progressSteps: stepsLog,
            error: settings.isEnglish
                ? 'Could not find recipe text in this video description (empty description, login wall, or recipe is spoken in audio). Paste the caption, scan a screenshot in "Photo", or dictate it with Voice.'
                : 'В описании этого видео не найден текст рецепта (описание пустое, закрытый профиль или рецепт проговорён голосом). Вставьте описание, загрузите скриншот во вкладке «По фото» или надиктуйте голосом.',
          );
        }

        final combinedText = [
          if (cleanTitle.isNotEmpty &&
              !cleanCaption.toLowerCase().startsWith(cleanTitle.toLowerCase()))
            cleanTitle,
          cleanCaption,
        ].join('\n\n').trim();

        final localDraft = parsePlainTextToRecipe(combinedText).copyWith(
          sourceUrl: normalizedUrl,
          photoUrl: social.thumbnailUrl,
          isImported: true,
        );
        final localIncomplete =
            localDraft.ingredients.isEmpty || localDraft.steps.isEmpty;
        final shouldUseAi = settings.hasAiKey ||
            (settings.hasEffectiveAiAccess &&
                (effectiveLocale != null || localIncomplete));

        Recipe? draft;
        var usedAi = false;
        if (shouldUseAi) {
          log(
            settings.hasAiKey
                ? 'Структурирование рецепта из соцсети через ${settings.aiProvider.label}...'
                : 'Структурирование рецепта из соцсети через встроенный ИИ ChefBook...',
          );
          draft = await _aiService.extractOrTranslateRecipe(
            rawContent: combinedText,
            settings: settings,
            sourceUrl: normalizedUrl,
            photoUrl: social.thumbnailUrl,
            translateToRussian: effectiveLocale == 'ru',
            targetLocale: effectiveLocale,
          );
          if (draft != null) usedAi = true;
        }
        draft ??= localDraft;
        return RecipeImportResult(
          recipe: draft.copyWith(
            sourceUrl: draft.sourceUrl ?? normalizedUrl,
            photoUrl: (draft.photoUrl == null || draft.photoUrl!.isEmpty)
                ? social.thumbnailUrl
                : draft.photoUrl,
            isImported: true,
          ),
          progressSteps: stepsLog,
          usedAiFallback: usedAi,
          translatedToRussian: usedAi && effectiveLocale == 'ru',
          translatedToLocale: usedAi ? effectiveLocale : null,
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
      final parsed = await _parseHtmlOffMainThread(htmlContent, normalizedUrl);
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
        if (settings.hasEffectiveAiAccess) {
          log(
            settings.hasAiKey
                ? 'Подключение AI-парсера (${settings.aiProvider.label})...'
                : 'Подключение встроенного ИИ ChefBook...',
          );
          final cleanText = await _stripHtmlOffMainThread(htmlContent);
          final aiDraft = await _aiService.extractOrTranslateRecipe(
            rawContent: cleanText,
            settings: settings,
            sourceUrl: normalizedUrl,
            photoUrl: draft?.photoUrl,
            translateToRussian: effectiveLocale == 'ru',
            targetLocale: effectiveLocale,
          );
          if (aiDraft != null) {
            draft = aiDraft.copyWith(isImported: true);
            usedAi = true;
            translated = effectiveLocale != null;
            log('AI успешно извлёк техкарту');
          }
        } else {
          log('Локальный парсер не нашёл полную разметку (AI недоступен)');
        }
      } else if (effectiveLocale != null &&
          UnitConverterService.needsTranslation(draft, effectiveLocale)) {
        if (settings.hasEffectiveAiAccess) {
          final label = settings.hasAiKey
              ? settings.aiProvider.label
              : 'ChefBook AI';
          log(
            effectiveLocale == 'en'
                ? 'Translating recipe to English via $label...'
                : 'Перевод рецепта на русский через $label...',
          );
          final translatedDraft = await _aiService.translateRecipe(
            recipe: draft,
            settings: settings,
            targetLocale: effectiveLocale,
          );
          if (translatedDraft != null) {
            draft = translatedDraft.copyWith(isImported: true);
            usedAi = true;
            translated = true;
            log(
              effectiveLocale == 'en'
                  ? 'Translated to English'
                  : 'Перевод на русский выполнен',
            );
          }
        } else {
          needsKeyForTranslation = true;
          log(
            effectiveLocale == 'en'
                ? 'Recipe is in another language (add an AI key in Settings for auto-translation)'
                : 'Рецепт на иностранном языке (добавьте AI-ключ в Настройках для автоперевода)',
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
        translatedToRussian: translated && effectiveLocale == 'ru',
        translatedToLocale: translated ? effectiveLocale : null,
        needsAiKeyForTranslation: needsKeyForTranslation,
      );
    } catch (e) {
      return RecipeImportResult(
        progressSteps: stepsLog,
        error: 'Ошибка при разборе страницы: $e',
      );
    }
  }

  /// Импорт из произвольного вставленного текста (работает 100% на Android и Web без CORS)
  Future<RecipeImportResult> importFromRawText({
    required String rawText,
    required AppSettings settings,
    bool translateToRussian = false,
    bool? translateToTargetLanguage,
    String? targetLocale,
    void Function(String step)? onProgress,
  }) async {
    final stepsLog = <String>[];
    void log(String s) {
      stepsLog.add(s);
      onProgress?.call(s);
    }

    final shouldTranslate = translateToTargetLanguage ?? translateToRussian;
    final effectiveLocale = shouldTranslate
        ? AppSettings.normalizeLocaleCode(
            targetLocale ??
                (translateToTargetLanguage != null
                    ? settings.localeCode
                    : 'ru'),
          )
        : null;

    try {
      final trimmed = rawText.trim();
      if (trimmed.isEmpty) {
        return const RecipeImportResult(error: 'Вставьте текст рецепта');
      }

      final localRecipe = parsePlainTextToRecipe(trimmed);
      final localIncomplete =
          localRecipe.ingredients.isEmpty || localRecipe.steps.isEmpty;
      final shouldUseAi = settings.hasAiKey ||
          (settings.hasEffectiveAiAccess &&
              (localIncomplete ||
                  (effectiveLocale != null &&
                      UnitConverterService.needsTranslation(
                        localRecipe,
                        effectiveLocale,
                      ))));

      if (shouldUseAi) {
        log(
          settings.hasAiKey
              ? 'Разбор текста через ${settings.aiProvider.label}...'
              : 'Разбор текста через встроенный ИИ ChefBook...',
        );
        final aiRecipe = await _aiService.extractOrTranslateRecipe(
          rawContent: trimmed,
          settings: settings,
          translateToRussian: effectiveLocale == 'ru',
          targetLocale: effectiveLocale,
        );
        if (aiRecipe != null) {
          log('AI структурировал ингредиенты и шаги');
          return RecipeImportResult(
            recipe: aiRecipe.copyWith(isImported: true),
            progressSteps: stepsLog,
            usedAiFallback: true,
            translatedToRussian: effectiveLocale == 'ru',
            translatedToLocale: effectiveLocale,
          );
        }
      }

      log('Локальный эвристический разбор текста...');
      return RecipeImportResult(
        recipe: localRecipe,
        progressSteps: stepsLog,
        needsAiKeyForTranslation: effectiveLocale != null &&
            !settings.hasEffectiveAiAccess &&
            UnitConverterService.needsTranslation(localRecipe, effectiveLocale),
      );
    } catch (e) {
      return RecipeImportResult(
        progressSteps: stepsLog,
        error: 'Ошибка при разборе текста: $e',
      );
    }
  }

  /// Кроссплатформенная загрузка HTML (Android/iOS — напрямую, Web — через свой прокси или CORS-фолбэк)
  /// с автодекодированием UTF-8 и Windows-1251 (povarenok.ru, russianfood.com).
  Future<String?> fetchHtml(
    String url, {
    String? searchProxyUrl,
    bool isWebOverride = kIsWeb,
  }) async {
    final headers = <String, String>{
      'Accept': 'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
      'Accept-Language': 'ru-RU,ru;q=0.9,en-US;q=0.8,en;q=0.7',
      if (!isWebOverride)
        'User-Agent':
            'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0.0.0 Safari/537.36',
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
    final pureHashtags = RegExp(r'^(?:#[\p{L}\p{N}_]+\s*)+$', unicode: true);
    final lines = text
        .split(RegExp(r'\r?\n'))
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty && !pureHashtags.hasMatch(l))
        .toList();

    final title = lines.isNotEmpty ? lines.first : 'Новый рецепт';
    final ingredients = <Ingredient>[];
    final steps = <RecipeStep>[];

    var mode = 'auto';
    String? currentIngSection;
    String? currentStepSection;

    void addParsedIngredientLine(String rawLine) {
      final parsed = IngredientParser.parseSectionOrItems(rawLine);
      if (parsed.section != null) {
        currentIngSection = parsed.section;
      }
      for (final item in parsed.items) {
        ingredients.add(
          IngredientParser.parseLine(item, section: currentIngSection),
        );
      }
    }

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
        addParsedIngredientLine(line);
      } else if (mode == 'steps') {
        if (line.length <= 55 &&
            line.endsWith(':') &&
            line.split(RegExp(r'\s+')).length <= 5) {
          currentStepSection = line.substring(0, line.length - 1).trim();
          continue;
        }
        final cleanedStep =
            line.replaceFirst(RegExp(r'^\d+[\.\)]\s*'), '').trim();
        steps.add(
          RecipeStep(
            id: _uuid.v4(),
            order: steps.length + 1,
            instruction: cleanedStep,
            timerSeconds: IngredientParser.extractTimerSeconds(cleanedStep),
            section: currentStepSection,
          ),
        );
      } else {
        final parsed = IngredientParser.parseSectionOrItems(line);
        if (parsed.section != null && parsed.items.isEmpty) {
          currentIngSection = parsed.section;
          continue;
        }
        if ((parsed.section != null && parsed.items.isNotEmpty) ||
            parsed.items.length >= 2) {
          if (parsed.section != null) {
            currentIngSection = parsed.section;
          }
          for (final item in parsed.items) {
            ingredients.add(
              IngredientParser.parseLine(item, section: currentIngSection),
            );
          }
          continue;
        }
        final looksLikeIng = line.length < 75 &&
            RegExp(
              r'\d+\s*(г|гр|кг|мл|л|шт|ст\.?л|ч\.?л|tbsp|tsp|cup|oz|g|ml)',
              caseSensitive: false,
            ).hasMatch(line);
        if (looksLikeIng) {
          addParsedIngredientLine(line);
        } else {
          final cleanedStep =
              line.replaceFirst(RegExp(r'^\d+[\.\)]\s*'), '').trim();
          steps.add(
            RecipeStep(
              id: _uuid.v4(),
              order: steps.length + 1,
              instruction: cleanedStep,
              timerSeconds: IngredientParser.extractTimerSeconds(cleanedStep),
              section: currentStepSection,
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
    String? currentSection;
    final rows = doc.querySelectorAll('table.ingr tr, .ingr_tr_0, .ingr_tr_1');
    for (final row in rows) {
      final text = _cleanHtmlText(row.text);
      if (text == null || text.isEmpty) continue;
      if (text.toLowerCase().startsWith('продукт')) continue;
      final parsed = IngredientParser.parseSectionOrItems(text);
      if (parsed.section != null) {
        currentSection = parsed.section;
      }
      for (final item in parsed.items) {
        ingredients.add(IngredientParser.parseLine(item, section: currentSection));
      }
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
      String? currentSection;
      for (final node in nodes) {
        final line = _cleanHtmlText(node.text);
        if (line != null && line.isNotEmpty) {
          final parsed = IngredientParser.parseSectionOrItems(line);
          if (parsed.section != null) {
            currentSection = parsed.section;
          }
          for (final item in parsed.items) {
            ingredients.add(
              IngredientParser.parseLine(item, section: currentSection),
            );
          }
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
      String? currentSection;
      for (final item in rawIngredients) {
        final line = _cleanHtmlText(item?.toString() ?? '');
        if (line != null && line.isNotEmpty) {
          final parsed = IngredientParser.parseSectionOrItems(line);
          if (parsed.section != null) {
            currentSection = parsed.section;
          }
          for (final entry in parsed.items) {
            ingredients.add(
              IngredientParser.parseLine(entry, section: currentSection),
            );
          }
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
    final entries = <({String text, String? section})>[];

    void collect(dynamic node, {String? section}) {
      if (node == null) return;
      if (node is String) {
        final cleaned = _cleanHtmlText(node);
        if (cleaned != null && cleaned.isNotEmpty) {
          final split = cleaned
              .split(RegExp(r'\r?\n+'))
              .map((s) => s.trim())
              .where((s) => s.length > 3);
          for (final s in split) {
            entries.add((text: s, section: section));
          }
        }
      } else if (node is List) {
        for (final item in node) {
          collect(item, section: section);
        }
      } else if (node is Map) {
        final map = Map<String, dynamic>.from(node);
        final type = map['@type']?.toString().toLowerCase() ?? '';
        if (type == 'howtosection' || map['itemListElement'] != null) {
          final secName = _cleanHtmlText(map['name']?.toString() ?? '');
          collect(
            map['itemListElement'],
            section: (secName != null && secName.isNotEmpty) ? secName : section,
          );
        } else {
          final text = map['text'] ?? map['name'];
          if (text != null) {
            final cleaned = _cleanHtmlText(text.toString());
            if (cleaned != null && cleaned.isNotEmpty) {
              entries.add((text: cleaned, section: section));
            }
          }
        }
      }
    }

    collect(raw);

    return [
      for (var i = 0; i < entries.length; i++)
        RecipeStep(
          id: _uuid.v4(),
          order: i + 1,
          instruction: entries[i].text,
          timerSeconds: IngredientParser.extractTimerSeconds(entries[i].text),
          section: entries[i].section,
        ),
    ];
  }

  static final RegExp _ingHeadingExactRegex = RegExp(
    r'^(?:ингредиенты|состав|продукты|вам понадобится|что понадобится|ingredients)\s*:?$',
  );
  static final RegExp _ingHeadingBroadRegex = RegExp(
    r'ингредиент|состав|продукты|ingredients',
  );
  static final RegExp _stepHeadingExactRegex = RegExp(
    r'^(?:приготовление|способ приготовления|как приготовить|пошаговый рецепт|инструкция|шаги|directions|instructions|method|preparation)\s*:?$',
  );
  static final RegExp _stepHeadingBroadRegex = RegExp(
    r'приготовлен|инструкц|шаги|directions|instructions|method|preparation',
  );
  static final RegExp _articleFooterStopRegex = RegExp(
    r'^(?:добавить в источники|поделиться|читайте также|все новости|топ новостей|нашли опечатку|комментарии|теги|реклама|подпишитесь|©)(?:\s|$|:)',
  );

  static Recipe? _extractMicrodataOrHeuristic(
    dom.Document doc, {
    String? sourceUrl,
  }) {
    final now = DateTime.now().toUtc();
    final recipeScopedName = _cleanHtmlText(
      doc.querySelector('[itemtype*="Recipe"] [itemprop="name"]')?.text ?? '',
    );
    final h1Title = _cleanHtmlText(doc.querySelector('h1')?.text ?? '');
    final ogTitle = _cleanHtmlText(_metaContent(doc, 'og:title') ?? '');
    final anyItemPropName = _cleanHtmlText(
      doc.querySelector('[itemprop="name"]')?.text ?? '',
    );
    final title = recipeScopedName ?? h1Title ?? ogTitle ?? anyItemPropName;
    if (title == null || title.isEmpty) return null;

    final description = _metaContent(doc, 'og:description') ?? '';
    final photoUrl = _metaContent(doc, 'og:image');

    final ingEls = doc.querySelectorAll(
      '[itemprop="recipeIngredient"], [itemprop="ingredients"]',
    );
    final ingredients = <Ingredient>[];
    String? microIngSection;
    for (final e in ingEls) {
      final line = _cleanHtmlText(e.text);
      if (line == null || line.isEmpty) continue;
      final parsed = IngredientParser.parseSectionOrItems(line);
      if (parsed.section != null) microIngSection = parsed.section;
      for (final item in parsed.items) {
        ingredients.add(
          IngredientParser.parseLine(item, section: microIngSection),
        );
      }
    }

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
      final ingHeading = _findHeadingBlock(
        doc,
        _ingHeadingExactRegex,
        _ingHeadingBroadRegex,
      );
      if (ingHeading != null) {
        String? currentSection;
        var sibling = ingHeading.nextElementSibling;
        var walked = 0;
        var stopped = false;

        bool handleIngParagraph(String rawText) {
          final lower = rawText.toLowerCase().replaceAll('ё', 'е');
          if (_stepHeadingExactRegex.hasMatch(lower) ||
              _articleFooterStopRegex.hasMatch(lower)) {
            return false;
          }
          final parsed = IngredientParser.parseSectionOrItems(rawText);
          if (parsed.section != null && parsed.items.isEmpty) {
            currentSection = parsed.section;
            return true;
          }
          if ((parsed.section != null && parsed.items.isNotEmpty) ||
              parsed.items.length >= 2) {
            if (parsed.section != null) {
              currentSection = parsed.section;
            }
            for (final item in parsed.items) {
              ingredients.add(
                IngredientParser.parseLine(item, section: currentSection),
              );
            }
            return true;
          }
          if (parsed.items.length == 1 &&
              _looksLikeStandaloneIngredientLine(parsed.items.first)) {
            ingredients.add(
              IngredientParser.parseLine(
                parsed.items.first,
                section: currentSection,
              ),
            );
            return true;
          }
          if (ingredients.isNotEmpty && rawText.length > 90) {
            return false;
          }
          return true;
        }

        while (sibling != null && walked < 35 && !stopped) {
          walked++;
          final tag = sibling.localName ?? '';
          if (tag == 'h1' ||
              tag == 'h2' ||
              const {'nav', 'footer', 'aside', 'form'}.contains(tag)) {
            break;
          }
          if (const {'script', 'style', 'noscript', 'svg'}.contains(tag)) {
            sibling = sibling.nextElementSibling;
            continue;
          }

          final sibText = _cleanHtmlText(sibling.text) ?? '';
          if (sibText.isEmpty) {
            sibling = sibling.nextElementSibling;
            continue;
          }
          final sibLower = sibText.toLowerCase().replaceAll('ё', 'е');
          if ((sibText.length <= 55 && _stepHeadingExactRegex.hasMatch(sibLower)) ||
              _articleFooterStopRegex.hasMatch(sibLower)) {
            break;
          }

          if (tag == 'ul' || tag == 'ol') {
            for (final li in sibling.querySelectorAll('li')) {
              final line = _cleanHtmlText(li.text);
              if (line != null && line.isNotEmpty) {
                final parsed = IngredientParser.parseSectionOrItems(line);
                if (parsed.section != null) {
                  currentSection = parsed.section;
                }
                for (final item in parsed.items) {
                  ingredients.add(
                    IngredientParser.parseLine(item, section: currentSection),
                  );
                }
              }
            }
          } else if (tag == 'h3' || tag == 'h4' || tag == 'h5') {
            if (sibText.length <= 60) {
              currentSection = sibText.replaceAll(RegExp(r':+$'), '').trim();
            }
          } else {
            final nestedLists = sibling.querySelectorAll('ul, ol');
            final nestedPs = sibling.querySelectorAll('p');
            if (nestedLists.isNotEmpty && nestedPs.isEmpty) {
              for (final li in sibling.querySelectorAll('li')) {
                final line = _cleanHtmlText(li.text);
                if (line != null && line.isNotEmpty) {
                  final parsed = IngredientParser.parseSectionOrItems(line);
                  if (parsed.section != null) {
                    currentSection = parsed.section;
                  }
                  for (final item in parsed.items) {
                    ingredients.add(
                      IngredientParser.parseLine(item, section: currentSection),
                    );
                  }
                }
              }
            } else if (nestedPs.isNotEmpty && tag != 'p') {
              for (final p in nestedPs) {
                final pText = _cleanHtmlText(p.text);
                if (pText == null || pText.isEmpty) continue;
                if (!handleIngParagraph(pText)) {
                  stopped = true;
                  break;
                }
              }
            } else {
              if (!handleIngParagraph(sibText)) {
                break;
              }
            }
          }

          sibling = sibling.nextElementSibling;
        }
      }
    }

    if (steps.isEmpty) {
      final stepHeading = _findHeadingBlock(
        doc,
        _stepHeadingExactRegex,
        _stepHeadingBroadRegex,
        maxLen: 55,
      );
      if (stepHeading != null) {
        String? currentStepSection;
        final seenSteps = <String>{};
        var sibling = stepHeading.nextElementSibling;
        var walked = 0;

        bool walkStepNode(dom.Element el) {
          final tag = el.localName ?? '';
          if (tag == 'h1' ||
              tag == 'h2' ||
              const {'nav', 'footer', 'aside', 'form'}.contains(tag)) {
            return false;
          }
          if (const {'script', 'style', 'noscript', 'svg', 'figure'}
              .contains(tag)) {
            return true;
          }

          final elText = _cleanHtmlText(el.text) ?? '';
          if (elText.isEmpty) return true;
          final elLower = elText.toLowerCase().replaceAll('ё', 'е');
          if (_articleFooterStopRegex.hasMatch(elLower)) {
            return false;
          }

          if (tag == 'ol' || tag == 'ul') {
            final metaAttr =
                '${el.className} ${el.id}'.toLowerCase();
            if (RegExp(r'tag|share|social|news|menu|related')
                .hasMatch(metaAttr)) {
              return true;
            }
            for (final li in el.querySelectorAll('li')) {
              final line = _cleanHtmlText(li.text);
              if (line != null && line.length > 4 && seenSteps.add(line)) {
                steps.add(
                  RecipeStep(
                    id: _uuid.v4(),
                    order: steps.length + 1,
                    instruction: line,
                    timerSeconds: IngredientParser.extractTimerSeconds(line),
                    section: currentStepSection,
                  ),
                );
              }
            }
            return true;
          }

          if (tag == 'h3' || tag == 'h4' || tag == 'h5') {
            if (elText.length <= 60) {
              currentStepSection =
                  elText.replaceAll(RegExp(r':+$'), '').trim();
            }
            return true;
          }

          if (tag == 'p' ||
              (tag == 'div' && el.querySelectorAll('p, ol, ul').isEmpty)) {
            if (RegExp(r'^(?:фото|текст|источник|автор|читайте)\s*:')
                .hasMatch(elLower)) {
              return true;
            }
            if (elText.length <= 55 &&
                elText.endsWith(':') &&
                elText.split(RegExp(r'\s+')).length <= 5) {
              currentStepSection =
                  elText.substring(0, elText.length - 1).trim();
            } else if (elText.length > 15 && seenSteps.add(elText)) {
              steps.add(
                RecipeStep(
                  id: _uuid.v4(),
                  order: steps.length + 1,
                  instruction: elText,
                  timerSeconds: IngredientParser.extractTimerSeconds(elText),
                  section: currentStepSection,
                ),
              );
            }
            return true;
          }

          for (final child in el.children) {
            if (!walkStepNode(child)) return false;
          }
          return true;
        }

        while (sibling != null && walked < 45) {
          walked++;
          if (!walkStepNode(sibling)) break;
          sibling = sibling.nextElementSibling;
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

  static dom.Element? _findHeadingBlock(
    dom.Document doc,
    RegExp exactPattern,
    RegExp broadPattern, {
    int maxLen = 50,
  }) {
    final candidates = doc.querySelectorAll('h2, h3, h4, h5, p, strong, b');
    for (final el in candidates) {
      final text = _cleanHtmlText(el.text);
      if (text == null || text.isEmpty || text.length > maxLen) continue;
      final lower = text.toLowerCase().replaceAll('ё', 'е');
      if (exactPattern.hasMatch(lower)) {
        if ((el.localName == 'strong' || el.localName == 'b') &&
            el.parent != null &&
            (el.parent!.localName == 'p' || el.parent!.localName == 'div') &&
            (_cleanHtmlText(el.parent!.text)?.length ?? 999) <= maxLen + 15) {
          return el.parent!;
        }
        return el;
      }
    }

    for (final el in doc.querySelectorAll('h2, h3, h4, h5')) {
      final text = _cleanHtmlText(el.text);
      if (text == null || text.isEmpty || text.length > maxLen) continue;
      final lower = text.toLowerCase().replaceAll('ё', 'е');
      if (!lower.contains('. ') && broadPattern.hasMatch(lower)) {
        return el;
      }
    }
    return null;
  }

  static bool _looksLikeStandaloneIngredientLine(String line) {
    if (line.length > 85) return false;
    return RegExp(
      r'\d+\s*(?:г|гр|кг|мл|л|шт|ст\.?л|ч\.?л|стакан\w*|зубч\w*|пуч\w*|щеп\w*|банк\w*|tbsp|tsp|cup\w*|oz|lb\w*|g|ml|kg|pcs)(?:\s|\.|,|;|$)|по вкусу|to taste',
      caseSensitive: false,
    ).hasMatch(line);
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

  String? _normalizeUrl(String raw) {
    var trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    final embedded = RegExp(r'https?://\S+', caseSensitive: false)
        .firstMatch(trimmed);
    if (embedded != null) {
      trimmed = embedded.group(0)!;
      trimmed = trimmed.replaceAll(RegExp(r'''[.,)!»"']+$'''), '');
    } else if (!trimmed.startsWith('http://') && !trimmed.startsWith('https://')) {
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

  /// Определяет ссылки на видео-соцсети (TikTok, Instagram Reels, YouTube Shorts, VK Клипы, Pinterest).
  static bool isSocialVideoUrl(String url) {
    final lower = url.toLowerCase();
    return lower.contains('tiktok.com') ||
        lower.contains('vm.tiktok.com') ||
        lower.contains('vt.tiktok.com') ||
        lower.contains('m.tiktok.com') ||
        lower.contains('instagram.com/reel') ||
        lower.contains('instagram.com/p/') ||
        lower.contains('instagram.com/tv/') ||
        lower.contains('instagram.com/share/') ||
        lower.contains('instagr.am/') ||
        lower.contains('youtube.com/shorts') ||
        lower.contains('youtube.com/watch') ||
        lower.contains('youtu.be/') ||
        lower.contains('vk.com/clip') ||
        lower.contains('vkvideo.ru') ||
        lower.contains('pinterest.') ||
        lower.contains('pin.it');
  }

  /// Отсекает стандартные заглушки/слоганы соцсетей (YouTube, TikTok, Instagram).
  static bool isSocialPlaceholderText(String? raw) {
    final s = (raw ?? '').trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
    if (s.isEmpty) return true;
    const exact = {
      'youtube',
      'tiktok',
      'tiktok - make your day',
      'instagram',
      'login • instagram',
      'login • instagram.',
      'войти • instagram',
    };
    if (exact.contains(s)) return true;
    return s.contains('смотрите любимые видео') ||
        s.contains('слушайте любимые песни') ||
        s.contains('enjoy the videos and music you love') ||
        s.contains('share them all with friends') ||
        s.contains('upload original content');
  }

  /// Удаляет хвостовые строки, состоящие исключительно из #хештегов.
  static String stripTrailingHashtagLines(String raw) {
    final lines = raw.split(RegExp(r'\r?\n')).toList();
    final pureTags = RegExp(r'^(?:#[\p{L}\p{N}_]+\s*)+$', unicode: true);
    while (lines.isNotEmpty) {
      final trimmed = lines.last.trim();
      if (trimmed.isEmpty || pureTags.hasMatch(trimmed)) {
        lines.removeLast();
      } else {
        break;
      }
    }
    return lines.join('\n').trim();
  }

  /// Разбор JSON `__UNIVERSAL_DATA_FOR_REHYDRATION__` или `SIGI_STATE` со страницы TikTok.
  static ({String title, String caption, String? thumbnailUrl, String? authorName})?
      parseTikTokHtmlStatic(String html) {
    String title = '';
    String caption = '';
    String? thumbnailUrl;
    String? authorName;

    void applyItem(dynamic item, dynamic shareMeta) {
      if (item is! Map) return;
      final contents = item['contents'];
      if (contents is List && contents.isNotEmpty) {
        final buf = <String>[];
        for (final entry in contents) {
          if (entry is Map) {
            buf.add(entry['desc']?.toString() ?? '');
          }
        }
        caption = buf.join('\n').trim();
      }
      if (caption.isEmpty) {
        caption = item['desc']?.toString().trim() ?? '';
      }
      if (caption.isEmpty && shareMeta is Map) {
        caption = shareMeta['desc']?.toString().trim() ?? '';
      }
      final imagePost = item['imagePost'];
      if (imagePost is Map) {
        final ipTitle = imagePost['title']?.toString().trim() ?? '';
        if (ipTitle.isNotEmpty && !caption.startsWith(ipTitle)) {
          title = ipTitle;
        }
        final cover = imagePost['cover'];
        if (cover is Map) {
          final imgUrl = cover['imageURL'];
          if (imgUrl is Map) {
            final urlList = imgUrl['urlList'];
            if (urlList is List && urlList.isNotEmpty) {
              final first = urlList.first?.toString().trim();
              if (first != null && first.startsWith('http')) {
                thumbnailUrl = first;
              }
            }
          }
        }
      }
      final author = item['author'];
      if (author is Map) {
        final nick = author['nickname']?.toString().trim() ?? '';
        final uniq = author['uniqueId']?.toString().trim() ?? '';
        if (nick.isNotEmpty) {
          authorName = nick;
        } else if (uniq.isNotEmpty) {
          authorName = uniq;
        }
      }
      final video = item['video'];
      if (video is Map && thumbnailUrl == null) {
        final cov = video['cover']?.toString().trim();
        final origin = video['originCover']?.toString().trim();
        if (cov != null && cov.startsWith('http')) {
          thumbnailUrl = cov;
        } else if (origin != null && origin.startsWith('http')) {
          thumbnailUrl = origin;
        }
      }
      if (caption.isEmpty && shareMeta is Map) {
        final st = shareMeta['title']?.toString().trim() ?? '';
        if (st.isNotEmpty && !isSocialPlaceholderText(st)) {
          title = title.isEmpty ? st : title;
        }
      }
      caption = stripTrailingHashtagLines(caption);
      if (isSocialPlaceholderText(caption)) caption = '';
      if (isSocialPlaceholderText(title)) title = '';
    }

    final rehydMatch = RegExp(
      r'''<script[^>]+id=["']__UNIVERSAL_DATA_FOR_REHYDRATION__["'][^>]*>([\s\S]*?)</script>''',
      caseSensitive: false,
    ).firstMatch(html);
    if (rehydMatch != null) {
      try {
        final decoded = jsonDecode(rehydMatch.group(1)!);
        if (decoded is Map) {
          final scope = decoded['__DEFAULT_SCOPE__'];
          final vd = scope is Map ? scope['webapp.video-detail'] : null;
          if (vd is Map) {
            final itemInfo = vd['itemInfo'];
            final itemStruct = itemInfo is Map ? itemInfo['itemStruct'] : null;
            applyItem(itemStruct, vd['shareMeta']);
          }
        }
      } catch (_) {}
    }

    if (caption.isEmpty && title.isEmpty) {
      final sigiMatch = RegExp(
        r'''<script[^>]+id=["']SIGI_STATE["'][^>]*>([\s\S]*?)</script>''',
        caseSensitive: false,
      ).firstMatch(html);
      if (sigiMatch != null) {
        try {
          final decoded = jsonDecode(sigiMatch.group(1)!);
          if (decoded is Map) {
            final itemMod = decoded['ItemModule'];
            if (itemMod is Map && itemMod.isNotEmpty) {
              applyItem(itemMod.values.first, null);
            }
          }
        } catch (_) {}
      }
    }

    if (caption.isEmpty && title.isEmpty) return null;
    return (
      title: title,
      caption: caption,
      thumbnailUrl: thumbnailUrl,
      authorName: authorName,
    );
  }

  /// Извлечь заголовок, описание и обложку видео/поста из TikTok, YouTube Shorts, Instagram Reels.
  Future<({String title, String caption, String? thumbnailUrl, String? authorName})>
      extractSocialVideoContent(
    String url, {
    String? searchProxyUrl,
    bool isWebOverride = kIsWeb,
  }) async {
    final lower = url.toLowerCase();
    final cleanProxy = _normalizeProxyBase(searchProxyUrl);

    String title = '';
    String caption = '';
    String? thumbnailUrl;
    String? authorName;

    // 1. Попытка через Cloudflare Worker `/social?url=...` (актуально на Web PWA и как фолбэк)
    if (isWebOverride && cleanProxy != null) {
      try {
        final resp = await _client
            .get(Uri.parse('$cleanProxy/social?url=${Uri.encodeComponent(url)}'))
            .timeout(const Duration(seconds: 12));
        if (resp.statusCode >= 200 && resp.statusCode < 300) {
          final decoded = jsonDecode(utf8.decode(resp.bodyBytes));
          if (decoded is Map) {
            final tRaw = decoded['title']?.toString().trim() ?? '';
            final cRaw = decoded['caption']?.toString().trim() ?? '';
            title = isSocialPlaceholderText(tRaw) ? '' : tRaw;
            caption = isSocialPlaceholderText(cRaw)
                ? ''
                : stripTrailingHashtagLines(cRaw);
            final t = decoded['thumbnailUrl']?.toString().trim();
            if (t != null && t.startsWith('http')) thumbnailUrl = t;
            final a = decoded['authorName']?.toString().trim();
            if (a != null && a.isNotEmpty) authorName = a;
            if (caption.isNotEmpty || title.isNotEmpty) {
              return (
                title: title,
                caption: caption,
                thumbnailUrl: thumbnailUrl,
                authorName: authorName,
              );
            }
          }
        }
      } catch (_) {}
    }

    // 2. TikTok: сначала HTML (__UNIVERSAL_DATA_FOR_REHYDRATION__ / SIGI_STATE), потом oEmbed и OG
    if (lower.contains('tiktok.com')) {
      final html = await fetchHtml(
        url,
        searchProxyUrl: searchProxyUrl,
        isWebOverride: isWebOverride,
      );
      if (html != null && html.isNotEmpty) {
        final parsedTt = parseTikTokHtmlStatic(html);
        if (parsedTt != null) {
          return parsedTt;
        }
      }

      try {
        final oembedUri = Uri.parse(
          'https://www.tiktok.com/oembed?url=${Uri.encodeComponent(url)}',
        );
        final resp =
            await _client.get(oembedUri).timeout(const Duration(seconds: 10));
        if (resp.statusCode >= 200 && resp.statusCode < 300) {
          final data = jsonDecode(utf8.decode(resp.bodyBytes));
          if (data is Map) {
            final rawTitle = data['title']?.toString().trim() ?? '';
            if (!isSocialPlaceholderText(rawTitle)) {
              title = rawTitle;
              caption = stripTrailingHashtagLines(rawTitle);
            }
            final t = data['thumbnail_url']?.toString().trim();
            if (t != null && t.startsWith('http')) thumbnailUrl = t;
            final a = data['author_name']?.toString().trim();
            if (a != null && a.isNotEmpty) authorName = a;
          }
        }
      } catch (_) {}

      if (caption.isEmpty && title.isEmpty && html != null && html.isNotEmpty) {
        final doc = html_parser.parse(html);
        final ogTitle = _extractMetaByPropOrName(doc, 'og:title');
        final ogDesc = _extractMetaByPropOrName(doc, 'og:description') ??
            _extractMetaByPropOrName(doc, 'description');
        if (!isSocialPlaceholderText(ogTitle)) title = ogTitle ?? '';
        if (!isSocialPlaceholderText(ogDesc)) {
          caption = stripTrailingHashtagLines(ogDesc ?? '');
        }
        thumbnailUrl ??= _extractMetaByPropOrName(doc, 'og:image');
      }

      return (
        title: title,
        caption: caption,
        thumbnailUrl: thumbnailUrl,
        authorName: authorName,
      );
    }

    // 3. YouTube Shorts / Watch (oEmbed + shortDescription, без слоганов YouTube)
    if (lower.contains('youtube.com') || lower.contains('youtu.be')) {
      try {
        final oembedUri = Uri.parse(
          'https://www.youtube.com/oembed?url=${Uri.encodeComponent(url)}&format=json',
        );
        final resp =
            await _client.get(oembedUri).timeout(const Duration(seconds: 10));
        if (resp.statusCode >= 200 && resp.statusCode < 300) {
          final data = jsonDecode(utf8.decode(resp.bodyBytes));
          if (data is Map) {
            final rawTitle = data['title']?.toString().trim() ?? '';
            if (!isSocialPlaceholderText(rawTitle)) title = rawTitle;
            final t = data['thumbnail_url']?.toString().trim();
            if (t != null && t.startsWith('http')) thumbnailUrl = t;
            final a = data['author_name']?.toString().trim();
            if (a != null && a.isNotEmpty) authorName = a;
          }
        }
      } catch (_) {}

      final html = await fetchHtml(
        url,
        searchProxyUrl: searchProxyUrl,
        isWebOverride: isWebOverride,
      );
      if (html != null && html.isNotEmpty) {
        final sdMatch =
            RegExp(r'"shortDescription":"((?:\\.|[^"\\])*)"').firstMatch(html);
        if (sdMatch != null) {
          try {
            final parsedSd = jsonDecode('"${sdMatch.group(1)}"').toString().trim();
            if (!isSocialPlaceholderText(parsedSd)) {
              caption = stripTrailingHashtagLines(parsedSd);
            }
          } catch (_) {}
        }
        if (caption.isEmpty) {
          final doc = html_parser.parse(html);
          final fallbackDesc = _extractMetaByPropOrName(doc, 'og:description') ??
              _extractMetaByPropOrName(doc, 'description');
          if (!isSocialPlaceholderText(fallbackDesc)) {
            caption = stripTrailingHashtagLines(fallbackDesc ?? '');
          }
          thumbnailUrl ??= _extractMetaByPropOrName(doc, 'og:image');
          if (title.isEmpty) {
            final ogTitle = _extractMetaByPropOrName(doc, 'og:title');
            if (!isSocialPlaceholderText(ogTitle)) title = ogTitle ?? '';
          }
        }
      }
      return (
        title: title,
        caption: caption,
        thumbnailUrl: thumbnailUrl,
        authorName: authorName,
      );
    }

    // 4. Instagram Reels / Posts / Share / Pinterest / остальные соцсети
    final html = await fetchHtml(
      url,
      searchProxyUrl: searchProxyUrl,
      isWebOverride: isWebOverride,
    );
    if (html != null && html.isNotEmpty) {
      final doc = html_parser.parse(html);
      final ogTitle = _extractMetaByPropOrName(doc, 'og:title');
      final ogDesc = _extractMetaByPropOrName(doc, 'og:description') ??
          _extractMetaByPropOrName(doc, 'description');
      if (!isSocialPlaceholderText(ogTitle)) title = ogTitle ?? '';
      if (!isSocialPlaceholderText(ogDesc)) caption = ogDesc ?? '';
      thumbnailUrl = _extractMetaByPropOrName(doc, 'og:image');
      if ((lower.contains('instagram.com') || lower.contains('instagr.am')) &&
          caption.isNotEmpty) {
        caption = caption
            .replaceFirst(
              RegExp(
                r'^[\d.,KMB]+\s+likes?,\s*[\d.,KMB]+\s+comments?\s*-\s*[^:]+:\s*["«]?',
                caseSensitive: false,
              ),
              '',
            )
            .replaceFirst(RegExp(r'["»]\s*$'), '')
            .trim();
        caption = stripTrailingHashtagLines(caption);
        if (isSocialPlaceholderText(caption)) caption = '';
      }
    }

    // Instagram /embed/captioned/ fallback при пустых OG-тегах
    if ((lower.contains('instagram.com') || lower.contains('instagr.am')) &&
        caption.isEmpty) {
      final codeMatch = RegExp(
        r'/(?:reel|p|tv)/([^/?#]+)',
        caseSensitive: false,
      ).firstMatch(url);
      if (codeMatch != null) {
        final embedHtml = await fetchHtml(
          'https://www.instagram.com/p/${codeMatch.group(1)}/embed/captioned/',
          searchProxyUrl: searchProxyUrl,
          isWebOverride: isWebOverride,
        );
        if (embedHtml != null && embedHtml.isNotEmpty) {
          final embedDoc = html_parser.parse(embedHtml);
          final capEl = embedDoc.querySelector('.Caption');
          if (capEl != null) {
            for (final rm in capEl.querySelectorAll('.CaptionUsername, .CaptionComments')) {
              rm.remove();
            }
            final rawCap = stripTrailingHashtagLines(capEl.text.trim());
            if (!isSocialPlaceholderText(rawCap)) caption = rawCap;
          }
          thumbnailUrl ??= embedDoc
              .querySelector('img.EmbeddedMediaImage')
              ?.attributes['src'];
        }
      }
    }

    return (
      title: title,
      caption: caption,
      thumbnailUrl: thumbnailUrl,
      authorName: authorName,
    );
  }

  static String? _extractMetaByPropOrName(dom.Document doc, String key) {
    final el = doc.querySelector('meta[property="$key"]') ??
        doc.querySelector('meta[name="$key"]');
    final val = el?.attributes['content']?.trim();
    return (val == null || val.isEmpty) ? null : val;
  }
}
