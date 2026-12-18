import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/app_settings.dart';
import '../models/ingredient.dart';
import '../models/recipe.dart';
import '../models/recipe_step.dart';
import 'unit_converter_service.dart';

/// Бесплатный онлайн-переводчик полных техкарт (название, описание, ингредиенты, заметки к продуктам, шаги и советы)
/// без необходимости API-ключа. Работает на Android, iOS и Web (CORS `*`).
class FreeTranslationService {
  final http.Client _client;

  FreeTranslationService({http.Client? client})
      : _client = client ?? http.Client();

  /// Перевести один текстовый фрагмент через бесплатный эндпоинт Google Translate (gtx)
  Future<String?> translateText(
    String text, {
    required String targetLocale,
    String sourceLocale = 'auto',
  }) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return trimmed;
    final tl = AppSettings.normalizeLocaleCode(targetLocale);

    final uri = Uri.https(
      'translate.googleapis.com',
      '/translate_a/single',
      {
        'client': 'gtx',
        'sl': sourceLocale,
        'tl': tl,
        'dt': 't',
        'q': trimmed,
      },
    );

    try {
      final response = await _client
          .get(uri, headers: const {'Accept': 'application/json'})
          .timeout(const Duration(seconds: 10));
      if (response.statusCode != 200) return null;
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is! List || decoded.isEmpty || decoded.first is! List) {
        return null;
      }
      final segments = decoded.first as List;
      final buf = StringBuffer();
      for (final seg in segments) {
        if (seg is List && seg.isNotEmpty && seg.first is String) {
          buf.write(seg.first as String);
        }
      }
      final result = buf.toString().trim();
      return result.isEmpty ? null : result;
    } catch (_) {
      return null;
    }
  }

  /// Батч-перевод списка строк с сохранением точного 1-к-1 порядка.
  /// Объединяет короткие строки в чанки (до ~1100 символов), чтобы перевести весь рецепт за 1–2 быстрых запроса.
  Future<List<String>?> translateBatch(
    List<String> items, {
    required String targetLocale,
  }) async {
    if (items.isEmpty) return const [];
    final results = List<String>.from(items);
    const maxChunkChars = 1100;
    const sep = '\n###\n';

    var index = 0;
    var anyTranslated = false;

    while (index < items.length) {
      final batchIndices = <int>[];
      final batchTexts = <String>[];
      var currentLen = 0;

      while (index < items.length) {
        final text = items[index].trim();
        if (text.isEmpty) {
          index++;
          continue;
        }
        final sanitized = text.replaceAll('\n', ' ').trim();
        final projected =
            currentLen + sanitized.length + (batchTexts.isEmpty ? 0 : sep.length);
        if (batchTexts.isNotEmpty && projected > maxChunkChars) {
          break;
        }
        batchIndices.add(index);
        batchTexts.add(sanitized);
        currentLen = projected;
        index++;
      }

      if (batchTexts.isEmpty) continue;

      if (batchTexts.length == 1) {
        final tr = await translateText(
          batchTexts.first,
          targetLocale: targetLocale,
        );
        if (tr != null && tr.isNotEmpty) {
          results[batchIndices.first] = tr;
          anyTranslated = true;
        }
        continue;
      }

      final joined = batchTexts.join(sep);
      final translatedBlock = await translateText(
        joined,
        targetLocale: targetLocale,
      );
      if (translatedBlock == null) {
        // Поштучный фолбэк для этого чанка
        for (var j = 0; j < batchIndices.length; j++) {
          final tr = await translateText(
            batchTexts[j],
            targetLocale: targetLocale,
          );
          if (tr != null && tr.isNotEmpty) {
            results[batchIndices[j]] = tr;
            anyTranslated = true;
          }
        }
        continue;
      }

      final splitParts = translatedBlock
          .split(RegExp(r'\s*###\s*'))
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();

      if (splitParts.length == batchIndices.length) {
        for (var j = 0; j < batchIndices.length; j++) {
          results[batchIndices[j]] = splitParts[j];
        }
        anyTranslated = true;
      } else {
        // Если переводчик склеил/изменил разделитель — аккуратно переводим поштучно
        for (var j = 0; j < batchIndices.length; j++) {
          final tr = await translateText(
            batchTexts[j],
            targetLocale: targetLocale,
          );
          if (tr != null && tr.isNotEmpty) {
            results[batchIndices[j]] = tr;
            anyTranslated = true;
          }
        }
      }
    }

    return anyTranslated ? results : null;
  }

  /// Полный перевод техкарты: название, описание, ингредиенты, заметки к продуктам, шаги и советы шефа.
  /// Сохраняет все граммовки, ТТК-потери, связи subRecipeId, таймеры и фото.
  Future<Recipe?> translateRecipe(
    Recipe recipe, {
    required String targetLocale,
  }) async {
    final target = AppSettings.normalizeLocaleCode(targetLocale);

    // Собираем все текстовые поля в единый плоский список с картой индексов
    final texts = <String>[];
    int addField(String? value) {
      final v = value?.trim() ?? '';
      if (v.isEmpty) return -1;
      texts.add(v);
      return texts.length - 1;
    }

    final titleIdx = addField(recipe.title);
    final descIdx = addField(recipe.description);

    final sectionIdxByName = <String, int>{};
    int addSection(String? sec) {
      final s = sec?.trim() ?? '';
      if (s.isEmpty) return -1;
      return sectionIdxByName.putIfAbsent(s, () => addField(s));
    }

    final ingNameIdx = <int>[];
    final ingNoteIdx = <int>[];
    final ingSectionIdx = <int>[];
    for (final ing in recipe.ingredients) {
      ingNameIdx.add(addField(ing.name));
      ingNoteIdx.add(addField(ing.note));
      ingSectionIdx.add(addSection(ing.section));
    }

    final stepTextIdx = <int>[];
    final stepTipIdx = <int>[];
    final stepSectionIdx = <int>[];
    for (final step in recipe.steps) {
      stepTextIdx.add(addField(step.instruction));
      stepTipIdx.add(addField(step.tip));
      stepSectionIdx.add(addSection(step.section));
    }

    if (texts.isEmpty) return recipe;

    final translated = await translateBatch(texts, targetLocale: target);
    if (translated == null) return null;

    String pick(int idx, String fallback) =>
        (idx >= 0 && idx < translated.length && translated[idx].isNotEmpty)
            ? translated[idx]
            : fallback;

    final nextIngredients = <Ingredient>[];
    for (var i = 0; i < recipe.ingredients.length; i++) {
      final ing = recipe.ingredients[i];
      final nextName = pick(ingNameIdx[i], ing.name);
      final nextNote = ingNoteIdx[i] >= 0
          ? pick(ingNoteIdx[i], ing.note ?? '')
          : ing.note;
      final nextSection = ingSectionIdx[i] >= 0
          ? pick(ingSectionIdx[i], ing.section ?? '')
          : ing.section;
      nextIngredients.add(
        ing.copyWith(
          name: nextName,
          unit: UnitConverterService.localizeUnit(ing.unit, target),
          note: nextNote,
          section: nextSection,
        ),
      );
    }

    final nextSteps = <RecipeStep>[];
    for (var i = 0; i < recipe.steps.length; i++) {
      final step = recipe.steps[i];
      final nextInstruction = pick(stepTextIdx[i], step.instruction);
      final nextTip = stepTipIdx[i] >= 0
          ? pick(stepTipIdx[i], step.tip ?? '')
          : step.tip;
      final nextSection = stepSectionIdx[i] >= 0
          ? pick(stepSectionIdx[i], step.section ?? '')
          : step.section;
      nextSteps.add(
        step.copyWith(
          instruction: nextInstruction,
          tip: nextTip,
          section: nextSection,
        ),
      );
    }

    return recipe.copyWith(
      title: pick(titleIdx, recipe.title),
      description: pick(descIdx, recipe.description),
      ingredients: nextIngredients,
      steps: nextSteps,
      updatedAt: DateTime.now().toUtc(),
    );
  }
}
