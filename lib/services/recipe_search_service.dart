import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:uuid/uuid.dart';

import '../data/curated_search_catalog.dart';
import '../models/ingredient.dart';
import '../models/recipe.dart';
import '../models/recipe_step.dart';
import 'ingredient_parser.dart';

/// Сервис поиска рецептов в интернете (TheMealDB Live API + курируемая русскоязычная база)
class RecipeSearchService {
  final http.Client _client;
  static const _uuid = Uuid();

  RecipeSearchService({http.Client? client}) : _client = client ?? http.Client();

  /// Поиск рецептов по русскому или английскому запросу
  Future<List<RecipeSearchResult>> searchRecipes(String query) async {
    final trimmed = query.trim();
    final results = <RecipeSearchResult>[];

    // 1. Локальные курируемые русскоязычные техкарты (мгновенно)
    results.addAll(CuratedSearchCatalog.searchLocalCurated(trimmed));

    // 2. Живой поиск через TheMealDB Public API (с переводом RU -> EN ключевого слова)
    final enQuery = CuratedSearchCatalog.translateQueryToEn(trimmed);
    try {
      final uri = Uri.parse(
        'https://www.themealdb.com/api/json/v1/1/search.php?s=${Uri.encodeQueryComponent(enQuery)}',
      );
      final resp = await _client.get(uri).timeout(const Duration(seconds: 10));
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body) as Map<String, dynamic>;
        final meals = data['meals'] as List<dynamic>?;
        if (meals != null) {
          for (final rawMeal in meals.take(16)) {
            if (rawMeal is Map) {
              final meal = Map<String, dynamic>.from(rawMeal);
              results.add(_mapMealDbItem(meal));
            }
          }
        }
      }
    } catch (_) {
      // Если нет сети, всё равно отдаём курируемые рецепты
    }

    return results;
  }

  /// Случайный рецепт для вдохновения шефа
  Future<RecipeSearchResult?> fetchRandomInspiration() async {
    try {
      final uri = Uri.parse('https://www.themealdb.com/api/json/v1/1/random.php');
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
          instruction: rawSteps[i].replaceFirst(RegExp(r'^STEP\s*\d+[:.\s]*', caseSensitive: false), ''),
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
}
