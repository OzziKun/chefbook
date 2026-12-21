import 'dart:convert';

import 'package:uuid/uuid.dart';

import '../models/ingredient.dart';
import '../models/recipe.dart';
import '../models/recipe_card_payload.dart';
import '../models/recipe_step.dart';

/// Кодек компактной безсерверной веб-карточки рецепта («ИЗИ, лови!»).
/// Кодирует техкарту прямо в `#r=<base64url>` ссылки `/chefbook/r/`,
/// чтобы карточка открывалась у любого человека в браузере даже без приложения.
abstract final class ViralShareCodec {
  static const String defaultWebCardBaseUrl =
      'https://ozzikun.github.io/chefbook/r/';
  static const _uuid = Uuid();

  static String encodeToken(
    Recipe recipe, {
    String chefName = '',
  }) {
    final compact = <String, dynamic>{
      'v': 2,
      't': recipe.title.trim(),
      if (recipe.description.trim().isNotEmpty) 'd': recipe.description.trim(),
      if (recipe.prepTimeMinutes > 0) 'p': recipe.prepTimeMinutes,
      if (recipe.cookTimeMinutes > 0) 'c': recipe.cookTimeMinutes,
      's': recipe.servings > 0 ? recipe.servings : 1,
      if (recipe.photoUrl != null && recipe.photoUrl!.startsWith('http'))
        'img': recipe.photoUrl!.trim(),
      if (chefName.trim().isNotEmpty) 'ch': chefName.trim(),
      'i': [
        for (final ing in recipe.ingredients)
          [
            ing.name,
            ing.amount,
            ing.unit,
            ing.note ?? '',
            ing.section ?? '',
          ],
      ],
      'st': [
        for (final st in recipe.steps)
          [
            st.instruction,
            st.timerSeconds ?? 0,
            st.tip ?? '',
            st.section ?? '',
          ],
      ],
    };
    final bytes = utf8.encode(jsonEncode(compact));
    return base64UrlEncode(bytes).replaceAll('=', '');
  }

  static String buildShareUrl(
    Recipe recipe, {
    String chefName = '',
    String baseUrl = defaultWebCardBaseUrl,
  }) {
    final cleanBase = baseUrl.endsWith('/') ? baseUrl : '$baseUrl/';
    final token = encodeToken(recipe, chefName: chefName);
    return '$cleanBase#r=$token';
  }

  /// Извлекает и декодирует `RecipeCardPayload` из полной ссылки (`#r=...`, `?r=...`, `#import=...`, `?import=...`) или голого токена.
  static RecipeCardPayload? tryDecode(String rawUrlOrToken) {
    final trimmed = rawUrlOrToken.trim();
    if (trimmed.isEmpty) return null;

    String? token;
    final paramMatch = RegExp(
      r'(?:[#?&])(?:r|import)=([A-Za-z0-9\-_]+)',
    ).firstMatch(trimmed);
    if (paramMatch != null) {
      token = paramMatch.group(1);
    } else if (RegExp(r'^[A-Za-z0-9\-_]{20,}$').hasMatch(trimmed)) {
      token = trimmed;
    }
    if (token == null || token.isEmpty) return null;

    try {
      final padded = base64Url.normalize(token);
      final jsonStr = utf8.decode(base64Url.decode(padded));
      final decoded = jsonDecode(jsonStr);
      if (decoded is! Map) return null;
      final map = Map<String, dynamic>.from(decoded);
      final title = map['t']?.toString().trim() ?? '';
      if (title.isEmpty) return null;

      final now = DateTime.now().toUtc();
      final rawIngs = (map['i'] as List<dynamic>?) ?? const [];
      final ingredients = <Ingredient>[];
      for (final raw in rawIngs) {
        if (raw is! List || raw.isEmpty) continue;
        final name = raw[0]?.toString().trim() ?? '';
        if (name.isEmpty) continue;
        final amount = raw.length > 1 && raw[1] is num
            ? (raw[1] as num).toDouble()
            : double.tryParse(raw.length > 1 ? raw[1].toString() : '') ?? 0;
        final unit = raw.length > 2 ? (raw[2]?.toString() ?? '') : '';
        final note = raw.length > 3 ? (raw[3]?.toString().trim() ?? '') : '';
        final section = raw.length > 4 ? (raw[4]?.toString().trim() ?? '') : '';
        ingredients.add(
          Ingredient(
            id: _uuid.v4(),
            name: name,
            amount: amount,
            unit: unit,
            note: note.isEmpty ? null : note,
            section: section.isEmpty ? null : section,
          ),
        );
      }

      final rawSteps = (map['st'] as List<dynamic>?) ?? const [];
      final steps = <RecipeStep>[];
      for (final raw in rawSteps) {
        if (raw is! List || raw.isEmpty) continue;
        final instruction = raw[0]?.toString().trim() ?? '';
        if (instruction.isEmpty) continue;
        final timerSec = raw.length > 1 && raw[1] is num
            ? (raw[1] as num).toInt()
            : int.tryParse(raw.length > 1 ? raw[1].toString() : '') ?? 0;
        final tip = raw.length > 2 ? (raw[2]?.toString().trim() ?? '') : '';
        final section = raw.length > 3 ? (raw[3]?.toString().trim() ?? '') : '';
        steps.add(
          RecipeStep(
            id: _uuid.v4(),
            order: steps.length + 1,
            instruction: instruction,
            timerSeconds: timerSec > 0 ? timerSec : null,
            tip: tip.isEmpty ? null : tip,
            section: section.isEmpty ? null : section,
          ),
        );
      }

      final imgUrl = map['img']?.toString().trim() ?? '';
      final chef = map['ch']?.toString().trim() ?? '';
      final recipe = Recipe(
        id: _uuid.v4(),
        title: title,
        description: map['d']?.toString().trim() ?? '',
        photoUrl: imgUrl.startsWith('http') ? imgUrl : null,
        placeholderColorIndex: title.hashCode.abs() % 6,
        prepTimeMinutes: ((map['p'] as num?)?.toInt() ?? 0).clamp(0, 1440),
        cookTimeMinutes: ((map['c'] as num?)?.toInt() ?? 0).clamp(0, 1440),
        servings: ((map['s'] as num?)?.toInt() ?? 4).clamp(1, 200),
        isImported: true,
        ingredients: ingredients,
        steps: steps,
        createdAt: now,
        updatedAt: now,
      );

      return RecipeCardPayload(
        sharedByChef: chef,
        sharedAt: now,
        recipe: recipe,
      );
    } catch (_) {
      return null;
    }
  }
}
