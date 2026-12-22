import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:uuid/uuid.dart';

import '../models/app_settings.dart';
import '../models/ingredient.dart';
import '../models/nutrition_info.dart';
import '../models/recipe.dart';
import '../models/recipe_step.dart';
import '../utils/studio_food_filter_engine.dart';
import 'ingredient_parser.dart';

/// Прямой REST-клиент ИИ (Google Gemini / OpenAI) для фолбэк-импорта, перевода на русский и расчёта КБЖУ
class AiService {
  final http.Client _client;
  static const _uuid = Uuid();

  AiService({http.Client? client}) : _client = client ?? http.Client();

  /// Извлечь структурированный рецепт из текста/HTML (и перевести на целевой язык: 'ru' | 'en')
  Future<Recipe?> extractOrTranslateRecipe({
    required String rawContent,
    required AppSettings settings,
    String? sourceUrl,
    String? photoUrl,
    bool translateToRussian = true,
    String? targetLocale,
  }) async {
    if (!settings.hasEffectiveAiAccess) return null;

    final effectiveLocale = targetLocale != null
        ? AppSettings.normalizeLocaleCode(targetLocale)
        : (translateToRussian ? 'ru' : null);
    final toRu = effectiveLocale == 'ru';
    final toEn = effectiveLocale == 'en';

    final truncated =
        rawContent.length > 8000 ? rawContent.substring(0, 8000) : rawContent;

    final langHint = toRu
        ? ' (на русском)'
        : (toEn ? ' (in English)' : '');
    final translateRule = toRu
        ? '- ОБЯЗАТЕЛЬНО переведи ВСЕ текстовые поля на грамотный кулинарный русский язык: title, description, каждый ingredients[].section, каждый ingredients[].name, каждый ingredients[].note (заметки к продуктам), каждый steps[].section, каждый steps[].instruction (шаги приготовления) и каждый steps[].tip (советы). Не оставляй английские фразы в note и steps.'
        : (toEn
            ? '- MANDATORY: Translate EVERY text field into natural, professional culinary English: title, description, every ingredients[].section, every ingredients[].name, every ingredients[].note, every steps[].section, every steps[].instruction, and every steps[].tip. Do not leave Russian text in notes or steps. Keep numeric amounts exact.'
            : '- Сохраняй исходный язык рецепта во всех полях без перевода.');
    final unitsRule = toEn
        ? '- Keep units normalized as: g, kg, ml, L, pcs, tbsp, tsp, cup, clove, pinch, bunch, to taste.'
        : (toRu
            ? '- Единицы измерения нормализуй в: г, кг, мл, л, шт, ст.л., ч.л., стакан, зубчик, щепотка, пучок, по вкусу.'
            : '- Сохраняй единицы измерения в языке оригинала рецепта (без принудительного перевода).');

    final prompt = '''
Ты профессиональный шеф-повар и парсер техкарт.
Извлеки рецепт из текста ниже и верни СТРОГО валидный JSON-объект (без markdown-обёрток) по схеме:
{
  "title": "Название блюда$langHint",
  "description": "Краткое описание подачи и вкуса$langHint",
  "prepTimeMinutes": 15,
  "cookTimeMinutes": 30,
  "servings": 4,
  "isPrep": false,
  "ingredients": [
    {"name": "Название продукта", "amount": 200, "unit": "${toEn ? 'g' : 'г'}", "note": "опционально", "section": "опционально: раздел, например Для бисквита / Для соуса"}
  ],
  "steps": [
    {"instruction": "Текст шага", "timerSeconds": 600, "tip": "опциональный совет шефа", "section": "опционально: раздел"}
  ]
}
Правила:
$unitsRule
- Если рецепт состоит из нескольких частей (например: бисквит, крем, суфле, глазурь, соус), укажи название части в поле "section" у соответствующих ингредиентов и шагов, иначе null.
- Если в шаге есть время готовки/варки/запекания, укажи его в timerSeconds (целое число секунд), иначе null.
$translateRule

Исходный текст:
$truncated
''';

    final jsonMap = await _requestJsonObject(prompt: prompt, settings: settings);
    if (jsonMap == null) return null;

    return _recipeFromJsonMap(
      jsonMap,
      sourceUrl: sourceUrl,
      photoUrl: photoUrl,
      toRu: toRu,
      toEn: toEn,
      preferEnglishFallback: toEn || (!toRu && settings.isEnglish),
    );
  }

  Recipe? _recipeFromJsonMap(
    Map<String, dynamic> jsonMap, {
    String? sourceUrl,
    String? photoUrl,
    required bool toRu,
    required bool toEn,
    required bool preferEnglishFallback,
  }) {
    final now = DateTime.now().toUtc();
    final rawIngredients = (jsonMap['ingredients'] as List<dynamic>?) ?? const [];
    final ingredients = rawIngredients.whereType<Map>().map((m) {
      final map = Map<String, dynamic>.from(m);
      final rawUnitStr = map['unit']?.toString().trim() ?? '';
      final effectiveUnit = rawUnitStr.isEmpty
          ? (preferEnglishFallback ? 'g' : 'г')
          : (toRu ? IngredientParser.normalizeUnit(rawUnitStr) : rawUnitStr);
      final rawSection = map['section']?.toString().trim();
      final rawNote = map['note']?.toString().trim();
      return Ingredient(
        id: _uuid.v4(),
        name: map['name']?.toString().trim() ??
            (preferEnglishFallback ? 'Ingredient' : 'Ингредиент'),
        amount: (map['amount'] as num?)?.toDouble() ?? 0,
        unit: effectiveUnit,
        note: (rawNote == null || rawNote.isEmpty) ? null : rawNote,
        section: (rawSection == null || rawSection.isEmpty) ? null : rawSection,
      );
    }).toList();

    final rawSteps = (jsonMap['steps'] as List<dynamic>?) ?? const [];
    final steps = <RecipeStep>[];
    for (var i = 0; i < rawSteps.length; i++) {
      final item = rawSteps[i];
      if (item is Map) {
        final map = Map<String, dynamic>.from(item);
        final text = map['instruction']?.toString().trim() ?? '';
        if (text.isEmpty) continue;
        final timerSec = (map['timerSeconds'] as num?)?.toInt() ??
            IngredientParser.extractTimerSeconds(text);
        final rawTip = map['tip']?.toString().trim();
        final rawSection = map['section']?.toString().trim();
        steps.add(
          RecipeStep(
            id: _uuid.v4(),
            order: steps.length + 1,
            instruction: text,
            timerSeconds: (timerSec != null && timerSec > 0) ? timerSec : null,
            tip: (rawTip == null || rawTip.isEmpty) ? null : rawTip,
            section: (rawSection == null || rawSection.isEmpty) ? null : rawSection,
          ),
        );
      } else if (item is String && item.trim().isNotEmpty) {
        steps.add(
          RecipeStep(
            id: _uuid.v4(),
            order: steps.length + 1,
            instruction: item.trim(),
            timerSeconds: IngredientParser.extractTimerSeconds(item),
          ),
        );
      }
    }

    final title = jsonMap['title']?.toString().trim() ?? '';
    if (title.isEmpty && ingredients.isEmpty && steps.isEmpty) {
      return null;
    }

    return Recipe(
      id: _uuid.v4(),
      title: title.isEmpty
          ? (preferEnglishFallback ? 'Imported recipe' : 'Импортированный рецепт')
          : title,
      description: jsonMap['description']?.toString().trim() ?? '',
      photoUrl: photoUrl,
      placeholderColorIndex: title.hashCode.abs() % 6,
      prepTimeMinutes: ((jsonMap['prepTimeMinutes'] as num?)?.toInt() ?? 0).clamp(0, 1440),
      cookTimeMinutes: ((jsonMap['cookTimeMinutes'] as num?)?.toInt() ?? 0).clamp(0, 1440),
      servings: ((jsonMap['servings'] as num?)?.toInt() ?? 4).clamp(1, 200),
      isPrep: jsonMap['isPrep'] == true,
      sourceUrl: sourceUrl,
      ingredients: ingredients,
      steps: steps,
      createdAt: now,
      updatedAt: now,
    );
  }

  /// Универсальный двусторонний перевод рецепта на целевой язык ('ru' | 'en')
  Future<Recipe?> translateRecipe({
    required Recipe recipe,
    required AppSettings settings,
    required String targetLocale,
  }) async {
    if (!settings.hasEffectiveAiAccess) return null;

    final compactJson = jsonEncode({
      'title': recipe.title,
      'description': recipe.description,
      'prepTimeMinutes': recipe.prepTimeMinutes,
      'cookTimeMinutes': recipe.cookTimeMinutes,
      'servings': recipe.servings,
      'isPrep': recipe.isPrep,
      'ingredients': recipe.ingredients
          .map((e) => {
                'name': e.name,
                'amount': e.amount,
                'unit': e.unit,
                'note': e.note,
                if (e.section != null) 'section': e.section,
              })
          .toList(),
      'steps': recipe.steps
          .map((s) => {
                'instruction': s.instruction,
                'timerSeconds': s.timerSeconds,
                'tip': s.tip,
                if (s.section != null) 'section': s.section,
              })
          .toList(),
    });

    final translated = await extractOrTranslateRecipe(
      rawContent: compactJson,
      settings: settings,
      sourceUrl: recipe.sourceUrl,
      photoUrl: recipe.photoUrl,
      translateToRussian: targetLocale == 'ru',
      targetLocale: targetLocale,
    );
    if (translated == null) return null;

    // Сохраняем ТТК-потери и subRecipeId по индексу, если количество ингредиентов совпало
    final preservedIngredients = <Ingredient>[];
    for (var i = 0; i < translated.ingredients.length; i++) {
      final tIng = translated.ingredients[i];
      if (i < recipe.ingredients.length) {
        final orig = recipe.ingredients[i];
        preservedIngredients.add(
          tIng.copyWith(
            id: orig.id,
            subRecipeId: orig.subRecipeId,
            section: tIng.section ?? orig.section,
            coldLossPercent: orig.coldLossPercent,
            hotLossPercent: orig.hotLossPercent,
            nutritionPer100gOverride: orig.nutritionPer100gOverride,
          ),
        );
      } else {
        preservedIngredients.add(tIng);
      }
    }

    final preservedSteps = <RecipeStep>[];
    for (var i = 0; i < translated.steps.length; i++) {
      final tStep = translated.steps[i];
      if (i < recipe.steps.length) {
        final origStep = recipe.steps[i];
        preservedSteps.add(
          tStep.copyWith(
            id: origStep.id,
            section: tStep.section ?? origStep.section,
          ),
        );
      } else {
        preservedSteps.add(tStep);
      }
    }

    return translated.copyWith(
      id: recipe.id,
      categoryIds: recipe.categoryIds,
      tagIds: recipe.tagIds,
      photoBase64: recipe.photoBase64,
      isFavorite: recipe.isFavorite,
      isPrep: recipe.isPrep,
      isImported: recipe.isImported,
      targetYieldGrams: recipe.targetYieldGrams,
      ingredients: preservedIngredients,
      steps: preservedSteps,
      manualNutritionOverride: recipe.manualNutritionOverride,
      createdAt: recipe.createdAt,
      updatedAt: DateTime.now().toUtc(),
    );
  }

  /// Перевод уже распарсенного рецепта на русский язык (обратная совместимость)
  Future<Recipe?> translateRecipeToRussian({
    required Recipe recipe,
    required AppSettings settings,
  }) {
    return translateRecipe(
      recipe: recipe,
      settings: settings,
      targetLocale: 'ru',
    );
  }

  /// ИИ-фолбэк расчёта КБЖУ на 100 г для нераспознанных ингредиентов
  Future<Map<String, NutritionInfo>> estimateNutritionForIngredients({
    required List<String> ingredientNames,
    required AppSettings settings,
  }) async {
    if (!settings.hasEffectiveAiAccess || ingredientNames.isEmpty) return {};

    final prompt = '''
Верни СТРОГО валидный JSON-объект с оценкой КБЖУ на 100 г сырого продукта для каждого ингредиента из списка:
${jsonEncode(ingredientNames)}

Формат ответа:
{
  "items": {
    "Точное название из списка": {"calories": 120, "protein": 5.0, "fat": 4.0, "carbs": 15.0}
  }
}
''';

    final jsonMap = await _requestJsonObject(prompt: prompt, settings: settings);
    if (jsonMap == null) return {};

    final rawItems = jsonMap['items'] is Map
        ? Map<String, dynamic>.from(jsonMap['items'] as Map)
        : jsonMap;

    final result = <String, NutritionInfo>{};
    for (final entry in rawItems.entries) {
      if (entry.value is Map) {
        result[entry.key] = NutritionInfo.fromJson(
          Map<String, dynamic>.from(entry.value as Map),
        );
      }
    }
    return result;
  }

  /// Голосовой Pro-режим: распознавание аудиозаписи и сборка структурированной техкарты
  Future<({Recipe? recipe, String? transcript, String? error})>
      extractRecipeFromAudio({
    required String base64Audio,
    required String mimeType,
    required AppSettings settings,
    String? localeCode,
  }) async {
    final isEn = settings.isEnglish;
    if (!settings.hasEffectiveAiAccess) {
      return (
        recipe: null,
        transcript: null,
        error: _noAiAccessMessage(settings),
      );
    }
    if (base64Audio.trim().isEmpty) {
      return (
        recipe: null,
        transcript: null,
        error: isEn ? 'Audio recording is empty' : 'Аудиозапись пуста',
      );
    }

    try {
      if (settings.aiProvider == AiProvider.gemini || _usesProxyGemini(settings)) {
        final effectiveLocale =
            (localeCode ?? settings.localeCode).trim().toLowerCase();
        final preferEn = effectiveLocale == 'en';
        final prompt = '''
Ты профессиональный шеф-повар и голосовой парсер техкарт.
Внимательно прослушай аудиозапись диктовки рецепта, точно расшифруй речь на том языке, на котором говорит пользователь (не переводи на другой язык), нормализуй разговорные количества ("полкило" -> 500 г, "пол чайной ложки" -> 0.5 ч.л., "полчаса" -> 1800 секунд) и верни СТРОГО валидный JSON-объект:
{
  "transcript": "Полная точная расшифровка речи текстом",
  "title": "Название блюда",
  "description": "Краткое описание подачи и вкуса",
  "prepTimeMinutes": 15,
  "cookTimeMinutes": 30,
  "servings": 4,
  "isPrep": false,
  "ingredients": [
    {"name": "Название продукта", "amount": 200, "unit": "${preferEn ? 'g' : 'г'}", "note": "опционально", "section": "опционально: раздел, например Для теста / Для соуса"}
  ],
  "steps": [
    {"instruction": "Текст шага", "timerSeconds": 600, "tip": "опциональный совет", "section": "опционально: раздел"}
  ]
}
Правила:
- Если диктуются отдельные компоненты (тесто, крем, соус), проставь название раздела в "section".
- Если указано время варки/запекания/жарки, рассчитай timerSeconds в секундах.
- Сохраняй исходный язык речи пользователя во всех полях.
''';
        final res = await _callGeminiWithAudio(
          prompt: prompt,
          base64Audio: base64Audio,
          mimeType: mimeType,
          settings: settings,
        );
        if (res.json == null) {
          return (
            recipe: null,
            transcript: null,
            error: res.error ??
                (isEn
                    ? 'Failed to parse audio via Gemini'
                    : 'Не удалось распознать аудио через Gemini'),
          );
        }
        final transcript = res.json!['transcript']?.toString().trim();
        final recipe = _recipeFromJsonMap(
          res.json!,
          toRu: !preferEn && !isEn,
          toEn: false,
          preferEnglishFallback: preferEn || isEn,
        );
        return (
          recipe: recipe,
          transcript: transcript,
          error: recipe == null
              ? (isEn ? 'Could not structure recipe' : 'Не удалось собрать техкарту')
              : null,
        );
      } else {
        final whisper = await _transcribeWithOpenAiWhisper(
          base64Audio: base64Audio,
          mimeType: mimeType,
          settings: settings,
          localeCode: localeCode,
        );
        final transcript = whisper.text?.trim() ?? '';
        if (transcript.isEmpty) {
          return (
            recipe: null,
            transcript: null,
            error: whisper.error ??
                (isEn
                    ? 'Whisper returned an empty transcript'
                    : 'Whisper вернул пустую расшифровку'),
          );
        }
        final recipe = await extractOrTranslateRecipe(
          rawContent: transcript,
          settings: settings,
          translateToRussian: false,
          targetLocale: null,
        );
        return (
          recipe: recipe,
          transcript: transcript,
          error: recipe == null
              ? (isEn
                  ? 'Audio transcribed, but GPT failed to build JSON recipe'
                  : 'Речь расшифрована, но модель не собрала JSON техкарты')
              : null,
        );
      }
    } catch (e) {
      return (
        recipe: null,
        transcript: null,
        error: isEn ? 'Audio processing error: $e' : 'Ошибка обработки аудио: $e',
      );
    }
  }

  /// Расшифровка голосовой заметки / диктовки в чистый текст (AI Pro)
  Future<({String? text, String? error})> transcribeAudioToText({
    required String base64Audio,
    required String mimeType,
    required AppSettings settings,
    String? localeCode,
  }) async {
    final isEn = settings.isEnglish;
    if (!settings.hasEffectiveAiAccess) {
      return (
        text: null,
        error: _noAiAccessMessage(settings),
      );
    }
    if (base64Audio.trim().isEmpty) {
      return (
        text: null,
        error: isEn ? 'Audio recording is empty' : 'Аудиозапись пуста',
      );
    }

    try {
      if (settings.aiProvider == AiProvider.gemini || _usesProxyGemini(settings)) {
        final res = await _callGeminiWithAudio(
          prompt:
              'Расшифруй аудиозапись дословно на языке оригинала с аккуратной кулинарной пунктуацией и верни СТРОГО JSON {"text": "..."}',
          base64Audio: base64Audio,
          mimeType: mimeType,
          settings: settings,
        );
        final text = res.json?['text']?.toString().trim();
        if (text != null && text.isNotEmpty) {
          return (text: text, error: null);
        }
        return (
          text: null,
          error: res.error ??
              (isEn ? 'Empty transcription result' : 'Пустой результат расшифровки'),
        );
      } else {
        return await _transcribeWithOpenAiWhisper(
          base64Audio: base64Audio,
          mimeType: mimeType,
          settings: settings,
          localeCode: localeCode,
        );
      }
    } catch (e) {
      return (
        text: null,
        error: isEn ? 'Transcription error: $e' : 'Ошибка расшифровки: $e',
      );
    }
  }

  /// Проверка Pro-режима распознавания речи на реальном кулинарном примере
  Future<({bool ok, String message, Recipe? sampleRecipe})>
      testVoiceProConnection(AppSettings settings) async {
    final isEn = settings.isEnglish;
    if (!settings.hasEffectiveAiAccess) {
      return (
        ok: false,
        message: _noAiAccessMessage(settings),
        sampleRecipe: null,
      );
    }

    final effectiveModel = _usesProxyGemini(settings)
        ? _effectiveGeminiModel(settings)
        : (settings.aiModel.trim().isEmpty
            ? settings.aiProvider.defaultModel
            : settings.aiModel.trim());
    final providerLabel = _usesProxyGemini(settings)
        ? 'ChefBook AI'
        : settings.aiProvider.label;
    final sampleText = isEn
        ? 'Tomato soup. Ingredients: two hundred grams ripe tomatoes, half a liter vegetable broth, half a teaspoon salt. Steps: simmer for half an hour.'
        : 'Борщ домашний. Ингредиенты: двести грамм говядины, полкило картофеля, пол чайной ложки соли. Приготовление: варить полчаса.';

    try {
      final prompt = '''
Ты шеф-парсер голосовой диктовки рецепта. Верни СТРОГО валидный JSON-объект по схеме:
{
  "title": "Название блюда",
  "description": "Кратко",
  "prepTimeMinutes": 10,
  "cookTimeMinutes": 30,
  "servings": 2,
  "isPrep": false,
  "ingredients": [{"name": "Продукт", "amount": 200, "unit": "${isEn ? 'g' : 'г'}"}],
  "steps": [{"instruction": "Шаг", "timerSeconds": 1800}]
}
Текст диктовки:
$sampleText
''';
      final result = await _requestJsonObjectDetailed(
        prompt: prompt,
        settings: settings,
      );
      if (result.json == null) {
        return (
          ok: false,
          message: result.error ??
              (isEn ? 'AI Pro check failed' : 'Не удалось проверить AI Pro'),
          sampleRecipe: null,
        );
      }

      final recipe = _recipeFromJsonMap(
        result.json!,
        toRu: !isEn,
        toEn: isEn,
        preferEnglishFallback: isEn,
      );
      if (recipe == null || recipe.ingredients.isEmpty) {
        return (
          ok: false,
          message: isEn
              ? 'Model responded, but did not return ingredients JSON.'
              : 'Модель ответила, но не вернула структурированные ингредиенты.',
          sampleRecipe: null,
        );
      }

      return (
        ok: true,
        message: isEn
            ? 'AI Pro ready ($providerLabel, $effectiveModel): "${recipe.title}" · ${recipe.ingredients.length} ing., ${recipe.steps.length} step(s)'
            : 'AI Pro готов ($providerLabel, $effectiveModel): «${recipe.title}» · ${recipe.ingredients.length} ингр., ${recipe.steps.length} шаг.',
        sampleRecipe: recipe,
      );
    } catch (e) {
      return (
        ok: false,
        message: isEn ? 'Connection error: $e' : 'Ошибка подключения: $e',
        sampleRecipe: null,
      );
    }
  }

  /// Фото-сканер рецепта (книга, рукописная тетрадка или скриншот из TikTok/Reels) — 1..3 изображения
  Future<({Recipe? recipe, String? error})> extractRecipeFromImages({
    required List<({String base64Data, String mimeType})> images,
    required AppSettings settings,
    bool translateToTarget = false,
    String? targetLocale,
  }) async {
    final isEn = settings.isEnglish;
    if (!settings.hasEffectiveAiAccess) {
      return (
        recipe: null,
        error: _noAiAccessMessage(settings),
      );
    }
    final validImages =
        images.where((img) => img.base64Data.trim().isNotEmpty).take(3).toList();
    if (validImages.isEmpty) {
      return (
        recipe: null,
        error: isEn ? 'Please attach at least one photo.' : 'Добавьте хотя бы одно фото.',
      );
    }

    final effectiveLocale = translateToTarget
        ? AppSettings.normalizeLocaleCode(targetLocale ?? settings.localeCode)
        : null;
    final toRu = effectiveLocale == 'ru';
    final toEn = effectiveLocale == 'en';
    final langRule = toRu
        ? 'Обязательно переведи все текстовые поля на грамотный кулинарный русский язык.'
        : (toEn
            ? 'Translate every text field into natural culinary English.'
            : 'Сохраняй исходный язык рецепта с фото без перевода.');

    final prompt = '''
Ты профессиональный шеф-повар и OCR-парсер кулинарных книг, рукописных карточек и скриншотов из TikTok/Instagram.
Внимательно прочитай текст на всех прикреплённых изображениях и собери СТРОГО валидный JSON-объект (без markdown):
{
  "title": "Название блюда",
  "description": "Краткое описание подачи и вкуса",
  "prepTimeMinutes": 15,
  "cookTimeMinutes": 30,
  "servings": 4,
  "isPrep": false,
  "ingredients": [
    {"name": "Продукт", "amount": 200, "unit": "${toEn || isEn ? 'g' : 'г'}", "note": "опционально", "section": "опционально"}
  ],
  "steps": [
    {"instruction": "Шаг приготовления", "timerSeconds": 600, "tip": "опциональный совет", "section": "опционально"}
  ]
}
Правила:
- Если рецепт состоит из частей (тесто, крем, соус, начинка), укажи название части в "section".
- Если в шаге есть время готовки/выпечки, укажи timerSeconds в секундах, иначе null.
- $langRule
''';

    try {
      final res = (settings.aiProvider == AiProvider.gemini || _usesProxyGemini(settings))
          ? await _callGeminiWithImages(
              prompt: prompt,
              images: validImages,
              settings: settings,
            )
          : await _callOpenAiWithImages(
              prompt: prompt,
              images: validImages,
              settings: settings,
            );
      if (res.json == null) {
        return (
          recipe: null,
          error: res.error ??
              (isEn
                  ? 'Failed to read recipe from photo.'
                  : 'Не удалось распознать рецепт с фото.'),
        );
      }
      final recipe = _recipeFromJsonMap(
        res.json!,
        toRu: toRu,
        toEn: toEn,
        preferEnglishFallback: toEn || (!toRu && isEn),
      );
      if (recipe == null) {
        return (
          recipe: null,
          error: isEn
              ? 'No structured recipe found on the image.'
              : 'На изображении не найден структурированный рецепт.',
        );
      }
      return (recipe: recipe.copyWith(isImported: true), error: null);
    } catch (e) {
      return (
        recipe: null,
        error: isEn ? 'Photo scan error: $e' : 'Ошибка распознавания фото: $e',
      );
    }
  }

  /// Короткий голосовой ответ ИИ-су-шефа прямо во время готовки (Hands-free Cook Mode)
  Future<({String? answer, String? error})> askChefDuringCooking({
    required Recipe recipe,
    required int currentStepIndex,
    required double scaleFactor,
    required String question,
    required AppSettings settings,
  }) async {
    final isEn = settings.isEnglish;
    if (!settings.hasEffectiveAiAccess) {
      return (
        answer: null,
        error: _noAiAccessMessage(settings),
      );
    }

    final safeIdx = recipe.steps.isEmpty
        ? 0
        : currentStepIndex.clamp(0, recipe.steps.length - 1);
    final stepText = recipe.steps.isEmpty
        ? ''
        : '${safeIdx + 1}/${recipe.steps.length}: ${recipe.steps[safeIdx].instruction}';
    final scaledIngredients = recipe.ingredients
        .map((i) {
          final amt = i.amount * scaleFactor;
          final amtStr = amt > 0
              ? (amt == amt.roundToDouble()
                  ? amt.round().toString()
                  : amt.toStringAsFixed(1))
              : '';
          return '- ${i.name}${amtStr.isNotEmpty ? ': $amtStr ${i.unit}' : (i.unit.isNotEmpty ? ': ${i.unit}' : '')}';
        })
        .join('\n');

    final prompt = '''
Ты спокойный и опытный су-шеф, помогаешь повару без рук прямо во время готовки (руки в тесте).
Ответь на вопрос коротко (1–3 предложения), без лишних вступлений, удобно для озвучки вслух.
Язык ответа: ${isEn ? 'English' : 'Русский'}.
Верни СТРОГО JSON {"answer": "..."}.

Рецепт: ${recipe.title}
Масштаб порций: x${scaleFactor.toStringAsFixed(2)}
Ингредиенты:
$scaledIngredients
Текущий шаг: $stepText
Вопрос повара: $question
''';

    final res = await _requestJsonObjectDetailed(
      prompt: prompt,
      settings: settings,
    );
    final answer = res.json?['answer']?.toString().trim();
    if (answer != null && answer.isNotEmpty) {
      return (answer: answer, error: null);
    }
    return (
      answer: null,
      error: res.error ??
          (isEn ? 'Could not get chef answer.' : 'Не удалось получить ответ шефа.'),
    );
  }

  /// Студийное ИИ-улучшение реального фото блюда (свет, цвет, композиция без подмены еды).
  /// Для Gemini сначала пробует генеративную ретушь `gemini-2.5-flash-image`,
  /// а при недоступности image-модели или для OpenAI подбирает точную цветокоррекцию через Vision.
  Future<
      ({
        Uint8List? generatedImageBytes,
        StudioFoodGradeConfig? suggestedGrade,
        String? studioNote,
        String? error,
      })> enhanceDishPhotoStudio({
    required String base64Image,
    required String mimeType,
    required AppSettings settings,
    StudioPhotoStyle style = StudioPhotoStyle.restaurant,
    StudioAspectRatio aspectRatio = StudioAspectRatio.portrait4x5,
  }) async {
    final isEn = settings.isEnglish;
    if (!settings.hasEffectiveAiAccess) {
      return (
        generatedImageBytes: null,
        suggestedGrade: null,
        studioNote: null,
        error: _noAiAccessMessage(settings),
      );
    }
    if (base64Image.trim().isEmpty) {
      return (
        generatedImageBytes: null,
        suggestedGrade: null,
        studioNote: null,
        error: isEn ? 'Photo is empty.' : 'Фото пустое.',
      );
    }

    // 1. Built-in proxy → Cloudflare Workers AI (FLUX.2 Klein 4B, free tier)
    if (_usesProxyGemini(settings)) {
      return _callProxyFluxPhotoStudio(
        base64Image: base64Image,
        mimeType: mimeType,
        settings: settings,
        style: style,
        aspectRatio: aspectRatio,
      );
    }

    // 2. User's own Gemini API key → Gemini Image Edit (with honest error)
    if (settings.aiProvider == AiProvider.gemini) {
      final imgEdit = await _callGeminiImageEdit(
        base64Image: base64Image,
        mimeType: mimeType,
        settings: settings,
        isEn: isEn,
        style: style,
        aspectRatio: aspectRatio,
      );
      if (imgEdit.imageBytes != null) {
        return (
          generatedImageBytes: imgEdit.imageBytes,
          suggestedGrade: null,
          studioNote: imgEdit.note ??
              (isEn
                  ? 'Studio scene generated by Gemini (${style.label(isEn: true)}, ${aspectRatio.shortLabel}).'
                  : 'Студийное фото создано в Gemini (${style.label(isEn: false)}, ${aspectRatio.shortLabel}).'),
          error: null,
        );
      }
      return (
        generatedImageBytes: null,
        suggestedGrade: null,
        studioNote: null,
        error: imgEdit.error ??
            (isEn
                ? 'Gemini image generation is unavailable for this key.'
                : 'Генерация фото недоступна для этого ключа Gemini.'),
      );
    }

    // 3. Non-Gemini BYOK (e.g. OpenAI): keep Vision color-grading fallback
    final gradePrompt = '''
Ты профессиональный фуд-стилист и колорист. Проанализируй это фото блюда и подбери оптимальную естественную цветокоррекцию (как мягкий ресторанный свет, без искусственности).
Верни СТРОГО JSON:
{
  "warmth": 0.14,
  "exposure": 0.08,
  "contrast": 1.15,
  "saturation": 1.18,
  "vignette": 0.18,
  "studioNote": "${isEn ? '1 short tip on why these settings improve this dish photo' : '1 короткая строка: что улучшили в свете и цвете'}"
}
Диапазоны: warmth (-0.4..0.4), exposure (-0.3..0.3), contrast (0.8..1.45), saturation (0.7..1.5), vignette (0.0..0.45).
''';

    final imgs = [(base64Data: base64Image, mimeType: mimeType)];
    final res = await _callOpenAiWithImages(
      prompt: gradePrompt,
      images: imgs,
      settings: settings,
    );

    if (res.json != null) {
      final grade = StudioFoodGradeConfig.fromJson(res.json!);
      return (
        generatedImageBytes: null,
        suggestedGrade: grade,
        studioNote: grade.note,
        error: null,
      );
    }

    return (
      generatedImageBytes: null,
      suggestedGrade: StudioFoodFilterEngine.presets.first,
      studioNote: null,
      error: res.error,
    );
  }

  Future<
      ({
        Uint8List? generatedImageBytes,
        StudioFoodGradeConfig? suggestedGrade,
        String? studioNote,
        String? error,
      })> _callProxyFluxPhotoStudio({
    required String base64Image,
    required String mimeType,
    required AppSettings settings,
    required StudioPhotoStyle style,
    required StudioAspectRatio aspectRatio,
  }) async {
    final isEn = settings.isEnglish;
    try {
      String uploadB64 = base64Image;
      String uploadMime = mimeType;
      try {
        final rawBytes = base64Decode(base64Image);
        final resized = await StudioFoodFilterEngine.resizeForReferenceImage(
          rawBytes,
          fallbackMimeType: mimeType,
          maxDimension: 512,
        );
        uploadB64 = base64Encode(resized.bytes);
        uploadMime = resized.mimeType;
      } catch (_) {}

      final base = _normalizeProxyBase(settings.searchProxyUrl!);
      final uri = Uri.parse('$base/ai/photo-studio');
      final response = await _client
          .post(
            uri,
            headers: const {
              'Content-Type': 'application/json',
              'X-ChefBook-Client': AppSettings.builtInAiClientTag,
              'X-ChefBook-App-Version': AppSettings.builtInAiAppVersion,
            },
            body: jsonEncode({
              'imageBase64': uploadB64,
              'mimeType': uploadMime,
              'style': style.apiValue,
              'aspectRatio': aspectRatio.apiValue,
            }),
          )
          .timeout(const Duration(seconds: 65));

      final bodyText = utf8.decode(response.bodyBytes, allowMalformed: true);
      Map<String, dynamic>? data;
      try {
        final decoded = jsonDecode(bodyText);
        if (decoded is Map<String, dynamic>) data = decoded;
      } catch (_) {}

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final outB64 = data?['imageBase64']?.toString().trim() ?? '';
        if (outB64.isEmpty) {
          return (
            generatedImageBytes: null,
            suggestedGrade: null,
            studioNote: null,
            error: isEn
                ? 'Photo studio returned an empty image.'
                : 'Фотостудия вернула пустой ответ.',
          );
        }
        final outBytes = base64Decode(outB64);
        final modelName = data?['model']?.toString() ?? 'FLUX.2 Klein 4B';
        return (
          generatedImageBytes: outBytes,
          suggestedGrade: null,
          studioNote: isEn
              ? 'Ready! ${style.label(isEn: true)} · ${aspectRatio.shortLabel} ($modelName)'
              : 'Готово! ${style.label(isEn: false)} · ${aspectRatio.shortLabel} ($modelName)',
          error: null,
        );
      }

      if ((response.statusCode == 503 &&
              data?['code']?.toString() == 'PHOTO_STUDIO_UNCONFIGURED') ||
          response.statusCode == 404) {
        return (
          generatedImageBytes: null,
          suggestedGrade: null,
          studioNote: null,
          error: isEn
              ? 'FLUX Photo Studio is not connected yet. Update worker.js and add the Workers AI binding named "AI" in Cloudflare.'
              : 'FLUX-студия пока не подключена. Обновите worker.js и добавьте привязку Workers AI с именем «AI» в Cloudflare.',
        );
      }

      final detail =
          data?['error']?.toString() ?? _extractApiErrorMessage(bodyText);
      return (
        generatedImageBytes: null,
        suggestedGrade: null,
        studioNote: null,
        error: detail != null && detail.isNotEmpty
            ? 'HTTP ${response.statusCode}: $detail'
            : (isEn
                ? 'Photo studio error (HTTP ${response.statusCode}).'
                : 'Ошибка фотостудии (HTTP ${response.statusCode}).'),
      );
    } on TimeoutException {
      return (
        generatedImageBytes: null,
        suggestedGrade: null,
        studioNote: null,
        error: isEn
            ? 'Photo generation timed out. Please try again.'
            : 'Превышено время ожидания генерации фото. Попробуйте ещё раз.',
      );
    } catch (e) {
      return (
        generatedImageBytes: null,
        suggestedGrade: null,
        studioNote: null,
        error: isEn ? 'Network error: $e' : 'Сетевая ошибка: $e',
      );
    }
  }

  bool _usesProxyGemini(AppSettings settings) =>
      !settings.hasAiKey && settings.canUseBuiltInAiProxy;

  String _normalizeProxyBase(String raw) {
    var trimmed = raw.trim();
    if (!trimmed.startsWith('http://') && !trimmed.startsWith('https://')) {
      trimmed = 'https://$trimmed';
    }
    while (trimmed.endsWith('/')) {
      trimmed = trimmed.substring(0, trimmed.length - 1);
    }
    return trimmed;
  }

  String _effectiveGeminiModel(AppSettings settings) {
    if (_usesProxyGemini(settings)) return AiProvider.gemini.defaultModel;
    final raw = settings.aiModel.trim();
    return raw.isEmpty ? AiProvider.gemini.defaultModel : raw;
  }

  String _noAiAccessMessage(AppSettings settings) {
    final isEn = settings.isEnglish;
    if (settings.isUsingTrialAiCredits && settings.freeAiCreditsRemaining <= 0) {
      return isEn
          ? 'Free AI trial credits used up (0/${AppSettings.defaultFreeAiCredits}). Reset the test counter in Settings or add your own API key.'
          : 'Бесплатные AI-запросы закончились (0/${AppSettings.defaultFreeAiCredits}). Сбросьте счётчик в Настройках или добавьте свой API-ключ.';
    }
    return isEn
        ? 'Add an AI API key in Settings to use this feature.'
        : 'Добавьте AI API-ключ в Настройках для работы этой функции.';
  }

  Future<http.Response> _postGeminiGenerateContent({
    required String model,
    required Map<String, dynamic> payload,
    required AppSettings settings,
    Duration timeout = const Duration(seconds: 25),
  }) {
    if (_usesProxyGemini(settings)) {
      final base = _normalizeProxyBase(settings.searchProxyUrl!);
      final uri = Uri.parse('$base/ai/gemini');
      return _client
          .post(
            uri,
            headers: const {
              'Content-Type': 'application/json',
              'X-ChefBook-Client': AppSettings.builtInAiClientTag,
              'X-ChefBook-App-Version': AppSettings.builtInAiAppVersion,
            },
            body: jsonEncode({
              'model': model,
              'payload': payload,
            }),
          )
          .timeout(timeout);
    }
    final apiKey = settings.aiApiKey.trim();
    final uri = Uri.parse(
      'https://generativelanguage.googleapis.com/v1beta/models/$model:generateContent',
    );
    return _client
        .post(
          uri,
          headers: {
            'Content-Type': 'application/json',
            'x-goog-api-key': apiKey,
          },
          body: jsonEncode(payload),
        )
        .timeout(timeout);
  }

  Future<({Map<String, dynamic>? json, String? error})> _callGeminiWithImages({
    required String prompt,
    required List<({String base64Data, String mimeType})> images,
    required AppSettings settings,
  }) async {
    final model = _effectiveGeminiModel(settings);
    final parts = <Map<String, dynamic>>[
      for (final img in images)
        {
          'inlineData': {
            'mimeType': img.mimeType.split(';').first.trim().isEmpty
                ? 'image/jpeg'
                : img.mimeType.split(';').first.trim(),
            'data': img.base64Data,
          },
        },
      {'text': prompt},
    ];
    final response = await _postGeminiGenerateContent(
      model: model,
      payload: {
        'contents': [
          {'parts': parts},
        ],
        'generationConfig': {
          'responseMimeType': 'application/json',
          'temperature': 0.2,
        },
      },
      settings: settings,
      timeout: const Duration(seconds: 45),
    );
    return _parseGeminiResponse(response);
  }

  Future<({Uint8List? imageBytes, String? note, String? error})>
      _callGeminiImageEdit({
    required String base64Image,
    required String mimeType,
    required AppSettings settings,
    required bool isEn,
    required StudioPhotoStyle style,
    required StudioAspectRatio aspectRatio,
  }) async {
    final scenePrompt = switch (style) {
      StudioPhotoStyle.restaurant =>
        'Place the exact dish and plate from this photo on a warm refined wooden restaurant table with subtle linen napkin, soft natural window lighting, shallow depth of field bokeh, appetizing crisp textures. Keep the EXACT same food and ingredients. Output aspect ratio ${aspectRatio.apiValue}.',
      StudioPhotoStyle.whiteTtk =>
        'Clean commercial culinary catalog studio photo for a recipe technical card (TTK). Place the exact dish and plate from this photo centered on a pure crisp solid white surface (#FFFFFF) with soft even studio lighting and a gentle natural contact shadow under the plate. Minimal pure white background with no props, keeping the EXACT same food and plating. Output aspect ratio ${aspectRatio.apiValue}.',
      StudioPhotoStyle.darkInstagram =>
        'Editorial dark moody Instagram food photography. Place the exact dish and plate from this photo on a textured dark slate and dark wood surface with dramatic directional studio lighting, appetizing highlights, rich contrast, shallow depth of field. Keep the EXACT same food and plating. Output aspect ratio ${aspectRatio.apiValue}.',
    };

    final cleanMime = mimeType.split(';').first.trim();
    const models = ['gemini-3.1-flash-lite-image', 'gemini-2.5-flash-image'];
    String? lastError;

    for (final model in models) {
      try {
        final response = await _postGeminiGenerateContent(
          model: model,
          payload: {
            'contents': [
              {
                'parts': [
                  {
                    'inlineData': {
                      'mimeType': cleanMime.isEmpty ? 'image/jpeg' : cleanMime,
                      'data': base64Image,
                    },
                  },
                  {'text': scenePrompt},
                ],
              },
            ],
            'generationConfig': {
              'responseModalities': ['TEXT', 'IMAGE'],
            },
          },
          settings: settings,
          timeout: const Duration(seconds: 50),
        );
        final bodyText = utf8.decode(response.bodyBytes, allowMalformed: true);
        if (response.statusCode < 200 || response.statusCode >= 300) {
          final apiErr = _extractApiErrorMessage(bodyText);
          lastError = response.statusCode == 429
              ? (isEn
                  ? 'Gemini image generation quota exceeded (HTTP 429).'
                  : 'Лимит генерации фото Gemini исчерпан (HTTP 429 — нужен платный ключ или бесплатный FLUX).')
              : (apiErr != null
                  ? 'HTTP ${response.statusCode}: $apiErr'
                  : 'HTTP ${response.statusCode}');
          continue;
        }
        final data = jsonDecode(bodyText);
        if (data is! Map) continue;
        final candidates = data['candidates'];
        if (candidates is! List || candidates.isEmpty) continue;
        final parts = candidates.first['content']?['parts'];
        if (parts is! List) continue;
        Uint8List? outBytes;
        String? note;
        for (final p in parts) {
          if (p is! Map) continue;
          final inline = p['inlineData'];
          if (inline is Map && inline['data'] != null) {
            final b64 = inline['data'].toString().trim();
            if (b64.isNotEmpty) {
              outBytes = base64Decode(b64);
            }
          } else if (p['text'] != null && p['thought'] != true) {
            final t = p['text'].toString().trim();
            if (t.isNotEmpty) note = t;
          }
        }
        if (outBytes != null) {
          return (imageBytes: outBytes, note: note, error: null);
        }
      } catch (e) {
        lastError = e.toString();
      }
    }
    return (imageBytes: null, note: null, error: lastError);
  }

  Future<({Map<String, dynamic>? json, String? error})> _callOpenAiWithImages({
    required String prompt,
    required List<({String base64Data, String mimeType})> images,
    required AppSettings settings,
  }) async {
    final model = settings.aiModel.trim().isEmpty
        ? AiProvider.openai.defaultModel
        : settings.aiModel.trim();
    final content = <Map<String, dynamic>>[
      {'type': 'text', 'text': prompt},
      for (final img in images)
        {
          'type': 'image_url',
          'image_url': {
            'url':
                'data:${img.mimeType.split(';').first.trim().isEmpty ? 'image/jpeg' : img.mimeType.split(';').first.trim()};base64,${img.base64Data}',
          },
        },
    ];
    final uri = Uri.parse('https://api.openai.com/v1/chat/completions');
    final response = await _client
        .post(
          uri,
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer ${settings.aiApiKey.trim()}',
          },
          body: jsonEncode({
            'model': model,
            'response_format': {'type': 'json_object'},
            'temperature': 0.2,
            'messages': [
              {'role': 'user', 'content': content},
            ],
          }),
        )
        .timeout(const Duration(seconds: 45));

    final bodyText = utf8.decode(response.bodyBytes, allowMalformed: true);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final apiErr = _extractApiErrorMessage(bodyText);
      return (
        json: null,
        error: apiErr != null
            ? 'HTTP ${response.statusCode}: $apiErr'
            : 'HTTP ${response.statusCode} от OpenAI API',
      );
    }
    final data = jsonDecode(bodyText) as Map<String, dynamic>;
    final choices = data['choices'] as List<dynamic>?;
    if (choices == null || choices.isEmpty) {
      return (json: null, error: 'OpenAI вернул пустой список choices');
    }
    final text = choices.first['message']?['content']?.toString() ?? '';
    final parsed = _decodeJsonLoose(text);
    if (parsed == null) {
      return (json: null, error: 'Ответ OpenAI не является валидным JSON');
    }
    return (json: parsed, error: null);
  }

  /// Быстрая проверка валидности API-ключа (или встроенного ChefBook AI) в Настройках
  Future<String> testConnection(AppSettings settings) async {
    if (!settings.hasEffectiveAiAccess) {
      return _noAiAccessMessage(settings);
    }
    try {
      final result = await _requestJsonObjectDetailed(
        prompt: 'Верни JSON {"status": "ok"}',
        settings: settings,
      );
      if (result.json != null) {
        if (_usesProxyGemini(settings)) {
          return 'Подключение успешно (ChefBook AI · ${_effectiveGeminiModel(settings)})';
        }
        final effectiveModel = settings.aiModel.trim().isEmpty
            ? settings.aiProvider.defaultModel
            : settings.aiModel.trim();
        return 'Подключение успешно (${settings.aiProvider.label}, $effectiveModel)';
      }
      return result.error ?? 'Не удалось получить корректный ответ от API';
    } catch (e) {
      return 'Ошибка подключения: $e';
    }
  }

  Future<Map<String, dynamic>?> _requestJsonObject({
    required String prompt,
    required AppSettings settings,
  }) async {
    final res = await _requestJsonObjectDetailed(
      prompt: prompt,
      settings: settings,
    );
    return res.json;
  }

  Future<({Map<String, dynamic>? json, String? error})>
      _requestJsonObjectDetailed({
    required String prompt,
    required AppSettings settings,
  }) async {
    try {
      if (settings.aiProvider == AiProvider.gemini || _usesProxyGemini(settings)) {
        return await _callGemini(prompt, settings);
      } else {
        return await _callOpenAi(prompt, settings);
      }
    } catch (e) {
      return (json: null, error: 'Сетевая ошибка: $e');
    }
  }

  Future<({Map<String, dynamic>? json, String? error})> _callGemini(
    String prompt,
    AppSettings settings,
  ) async {
    final model = _effectiveGeminiModel(settings);
    final response = await _postGeminiGenerateContent(
      model: model,
      payload: {
        'contents': [
          {
            'parts': [
              {'text': prompt},
            ],
          },
        ],
        'generationConfig': {
          'responseMimeType': 'application/json',
          'temperature': 0.2,
        },
      },
      settings: settings,
      timeout: const Duration(seconds: 25),
    );

    return _parseGeminiResponse(response);
  }

  Future<({Map<String, dynamic>? json, String? error})> _callGeminiWithAudio({
    required String prompt,
    required String base64Audio,
    required String mimeType,
    required AppSettings settings,
  }) async {
    final model = _effectiveGeminiModel(settings);
    final cleanMime = mimeType.split(';').first.trim();
    final response = await _postGeminiGenerateContent(
      model: model,
      payload: {
        'contents': [
          {
            'parts': [
              {
                'inlineData': {
                  'mimeType': cleanMime.isEmpty ? 'audio/mp4' : cleanMime,
                  'data': base64Audio,
                },
              },
              {'text': prompt},
            ],
          },
        ],
        'generationConfig': {
          'responseMimeType': 'application/json',
          'temperature': 0.2,
        },
      },
      settings: settings,
      timeout: const Duration(seconds: 45),
    );

    return _parseGeminiResponse(response);
  }

  Future<({String? text, String? error})> _transcribeWithOpenAiWhisper({
    required String base64Audio,
    required String mimeType,
    required AppSettings settings,
    String? localeCode,
  }) async {
    final bytes = base64Decode(base64Audio);
    final cleanMime = mimeType.split(';').first.trim();
    final req = http.MultipartRequest(
      'POST',
      Uri.parse('https://api.openai.com/v1/audio/transcriptions'),
    );
    req.headers['Authorization'] = 'Bearer ${settings.aiApiKey.trim()}';
    req.fields['model'] = 'whisper-1';
    final lang = (localeCode ?? settings.localeCode).trim().toLowerCase();
    if (lang == 'ru' || lang == 'en') {
      req.fields['language'] = lang;
    }
    req.files.add(
      http.MultipartFile.fromBytes(
        'file',
        bytes,
        filename: _audioFilenameForMime(cleanMime),
      ),
    );

    final streamed = await _client.send(req).timeout(const Duration(seconds: 45));
    final response = await http.Response.fromStream(streamed);
    final bodyText = utf8.decode(response.bodyBytes, allowMalformed: true);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final apiErr = _extractApiErrorMessage(bodyText);
      return (
        text: null,
        error: apiErr != null
            ? 'HTTP ${response.statusCode}: $apiErr'
            : 'HTTP ${response.statusCode} от OpenAI Whisper',
      );
    }

    final decoded = jsonDecode(bodyText);
    if (decoded is Map) {
      final text = decoded['text']?.toString().trim();
      if (text != null && text.isNotEmpty) {
        return (text: text, error: null);
      }
    }
    return (text: null, error: 'Whisper вернул пустой ответ');
  }

  String _audioFilenameForMime(String mimeType) {
    final lower = mimeType.toLowerCase();
    if (lower.contains('webm')) return 'dictation.webm';
    if (lower.contains('ogg')) return 'dictation.ogg';
    if (lower.contains('wav')) return 'dictation.wav';
    if (lower.contains('mpeg') || lower.contains('mp3')) return 'dictation.mp3';
    return 'dictation.m4a';
  }

  ({Map<String, dynamic>? json, String? error}) _parseGeminiResponse(
    http.Response response,
  ) {
    final bodyText = utf8.decode(response.bodyBytes, allowMalformed: true);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final apiErr = _extractApiErrorMessage(bodyText);
      return (
        json: null,
        error: apiErr != null
            ? 'HTTP ${response.statusCode}: $apiErr'
            : 'HTTP ${response.statusCode} от Gemini API',
      );
    }

    final data = jsonDecode(bodyText) as Map<String, dynamic>;
    final candidates = data['candidates'] as List<dynamic>?;
    if (candidates == null || candidates.isEmpty) {
      return (json: null, error: 'Gemini вернул пустой список candidates');
    }
    final parts = candidates.first['content']?['parts'] as List<dynamic>?;
    if (parts == null || parts.isEmpty) {
      return (json: null, error: 'Gemini вернул пустой ответ');
    }

    // В моделях Gemini 3.x первый part может быть thought-блоком — берём не-thought текст
    final answerParts = <String>[];
    for (final p in parts) {
      if (p is Map && p['thought'] != true) {
        final t = p['text']?.toString() ?? '';
        if (t.trim().isNotEmpty) answerParts.add(t);
      }
    }
    final text = answerParts.isNotEmpty
        ? answerParts.join('\n')
        : (parts.last is Map ? (parts.last as Map)['text']?.toString() ?? '' : '');

    final parsed = _decodeJsonLoose(text);
    if (parsed == null) {
      return (json: null, error: 'Ответ модели не является валидным JSON');
    }
    return (json: parsed, error: null);
  }

  Future<({Map<String, dynamic>? json, String? error})> _callOpenAi(
    String prompt,
    AppSettings settings,
  ) async {
    final model = settings.aiModel.trim().isEmpty
        ? AiProvider.openai.defaultModel
        : settings.aiModel.trim();
    final uri = Uri.parse('https://api.openai.com/v1/chat/completions');
    final response = await _client
        .post(
          uri,
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer ${settings.aiApiKey.trim()}',
          },
          body: jsonEncode({
            'model': model,
            'response_format': {'type': 'json_object'},
            'temperature': 0.2,
            'messages': [
              {'role': 'user', 'content': prompt},
            ],
          }),
        )
        .timeout(const Duration(seconds: 25));

    final bodyText = utf8.decode(response.bodyBytes, allowMalformed: true);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final apiErr = _extractApiErrorMessage(bodyText);
      return (
        json: null,
        error: apiErr != null
            ? 'HTTP ${response.statusCode}: $apiErr'
            : 'HTTP ${response.statusCode} от OpenAI API',
      );
    }

    final data = jsonDecode(bodyText) as Map<String, dynamic>;
    final choices = data['choices'] as List<dynamic>?;
    if (choices == null || choices.isEmpty) {
      return (json: null, error: 'OpenAI вернул пустой список choices');
    }
    final text = choices.first['message']?['content']?.toString() ?? '';
    final parsed = _decodeJsonLoose(text);
    if (parsed == null) {
      return (json: null, error: 'Ответ OpenAI не является валидным JSON');
    }
    return (json: parsed, error: null);
  }

  String? _extractApiErrorMessage(String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map && decoded['error'] is Map) {
        final err = decoded['error'] as Map;
        final msg = err['message']?.toString().trim();
        final status = err['status']?.toString().trim();
        if (msg != null && msg.isNotEmpty) {
          return status != null && status.isNotEmpty ? '$status — $msg' : msg;
        }
      }
    } catch (_) {}
    return null;
  }

  Map<String, dynamic>? _decodeJsonLoose(String raw) {
    var cleaned = raw.trim();
    cleaned = cleaned.replaceFirst(RegExp(r'^```(?:json)?\s*'), '');
    cleaned = cleaned.replaceFirst(RegExp(r'\s*```$'), '');
    final start = cleaned.indexOf('{');
    final end = cleaned.lastIndexOf('}');
    if (start >= 0 && end > start) {
      cleaned = cleaned.substring(start, end + 1);
    }
    try {
      final decoded = jsonDecode(cleaned);
      if (decoded is Map<String, dynamic>) return decoded;
    } catch (_) {}
    return null;
  }
}
