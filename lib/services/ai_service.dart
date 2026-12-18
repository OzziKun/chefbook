import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:uuid/uuid.dart';

import '../models/app_settings.dart';
import '../models/ingredient.dart';
import '../models/nutrition_info.dart';
import '../models/recipe.dart';
import '../models/recipe_step.dart';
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
    if (!settings.hasAiKey) return null;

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
    if (!settings.hasAiKey) return null;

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
    if (!settings.hasAiKey || ingredientNames.isEmpty) return {};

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
    if (!settings.hasAiKey) {
      return (
        recipe: null,
        transcript: null,
        error: isEn
            ? 'API key is required for AI Pro voice mode'
            : 'Укажите AI API-ключ для голосового Pro-режима',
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
      if (settings.aiProvider == AiProvider.gemini) {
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
    if (!settings.hasAiKey) {
      return (
        text: null,
        error: isEn
            ? 'API key is required for AI transcription'
            : 'Укажите AI API-ключ для расшифровки речи',
      );
    }
    if (base64Audio.trim().isEmpty) {
      return (
        text: null,
        error: isEn ? 'Audio recording is empty' : 'Аудиозапись пуста',
      );
    }

    try {
      if (settings.aiProvider == AiProvider.gemini) {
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
    if (!settings.hasAiKey) {
      return (
        ok: false,
        message: isEn
            ? 'Enter an API key first to test AI Pro voice mode.'
            : 'Сначала введите API-ключ для проверки AI Pro.',
        sampleRecipe: null,
      );
    }

    final effectiveModel = settings.aiModel.trim().isEmpty
        ? settings.aiProvider.defaultModel
        : settings.aiModel.trim();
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
            ? 'AI Pro ready (${settings.aiProvider.label}, $effectiveModel): "${recipe.title}" · ${recipe.ingredients.length} ing., ${recipe.steps.length} step(s)'
            : 'AI Pro готов (${settings.aiProvider.label}, $effectiveModel): «${recipe.title}» · ${recipe.ingredients.length} ингр., ${recipe.steps.length} шаг.',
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

  /// Быстрая проверка валидности API-ключа в Настройках
  Future<String> testConnection(AppSettings settings) async {
    if (!settings.hasAiKey) {
      return 'Укажите API-ключ для проверки';
    }
    try {
      final result = await _requestJsonObjectDetailed(
        prompt: 'Верни JSON {"status": "ok"}',
        settings: settings,
      );
      if (result.json != null) {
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
      if (settings.aiProvider == AiProvider.gemini) {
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
    final model = settings.aiModel.trim().isEmpty
        ? AiProvider.gemini.defaultModel
        : settings.aiModel.trim();
    final apiKey = settings.aiApiKey.trim();
    final uri = Uri.parse(
      'https://generativelanguage.googleapis.com/v1beta/models/$model:generateContent',
    );
    final response = await _client
        .post(
          uri,
          headers: {
            'Content-Type': 'application/json',
            'x-goog-api-key': apiKey,
          },
          body: jsonEncode({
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
          }),
        )
        .timeout(const Duration(seconds: 25));

    return _parseGeminiResponse(response);
  }

  Future<({Map<String, dynamic>? json, String? error})> _callGeminiWithAudio({
    required String prompt,
    required String base64Audio,
    required String mimeType,
    required AppSettings settings,
  }) async {
    final model = settings.aiModel.trim().isEmpty
        ? AiProvider.gemini.defaultModel
        : settings.aiModel.trim();
    final apiKey = settings.aiApiKey.trim();
    final cleanMime = mimeType.split(';').first.trim();
    final uri = Uri.parse(
      'https://generativelanguage.googleapis.com/v1beta/models/$model:generateContent',
    );
    final response = await _client
        .post(
          uri,
          headers: {
            'Content-Type': 'application/json',
            'x-goog-api-key': apiKey,
          },
          body: jsonEncode({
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
          }),
        )
        .timeout(const Duration(seconds: 45));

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
