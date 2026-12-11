import 'dart:convert';

import 'category.dart';
import 'recipe.dart';
import 'recipe_tag.dart';

/// Файл-техкарта `.chefcard` для передачи одного рецепта вместе с фото,
/// подписью шефа и всеми вложенными заготовками (ПФ) через Telegram / WhatsApp / AirDrop.
class RecipeCardPayload {
  static const String payloadTypeValue = 'recipe_card';
  static const int currentSchemaVersion = 1;

  final int schemaVersion;
  final String sharedByChef;
  final DateTime sharedAt;
  final Recipe recipe;
  final List<Recipe> subRecipes;
  final List<Category> categories;
  final List<RecipeTag> tags;

  const RecipeCardPayload({
    this.schemaVersion = currentSchemaVersion,
    this.sharedByChef = '',
    required this.sharedAt,
    required this.recipe,
    this.subRecipes = const [],
    this.categories = const [],
    this.tags = const [],
  });

  String get displayChefName => sharedByChef.trim();
  bool get hasChefName => displayChefName.isNotEmpty;

  Map<String, dynamic> toJson() => {
        'payloadType': payloadTypeValue,
        'schemaVersion': schemaVersion,
        if (displayChefName.isNotEmpty) 'sharedByChef': displayChefName,
        'sharedAt': sharedAt.toUtc().toIso8601String(),
        'recipe': recipe.toJson(),
        if (subRecipes.isNotEmpty)
          'subRecipes': subRecipes.map((e) => e.toJson()).toList(),
        if (categories.isNotEmpty)
          'categories': categories.map((e) => e.toJson()).toList(),
        if (tags.isNotEmpty) 'tags': tags.map((e) => e.toJson()).toList(),
      };

  String toPrettyJson() => const JsonEncoder.withIndent('  ').convert(toJson());

  factory RecipeCardPayload.fromJson(Map<String, dynamic> json) {
    final recipeMap = json['recipe'];
    if (recipeMap is! Map) {
      throw const FormatException('Missing recipe object in .chefcard payload');
    }
    return RecipeCardPayload(
      schemaVersion:
          (json['schemaVersion'] as num?)?.toInt() ?? currentSchemaVersion,
      sharedByChef: json['sharedByChef']?.toString().trim() ?? '',
      sharedAt:
          DateTime.tryParse(json['sharedAt']?.toString() ?? '')?.toUtc() ??
              DateTime.now().toUtc(),
      recipe: Recipe.fromJson(Map<String, dynamic>.from(recipeMap)),
      subRecipes: (json['subRecipes'] as List<dynamic>?)
              ?.whereType<Map>()
              .map((e) => Recipe.fromJson(Map<String, dynamic>.from(e)))
              .toList() ??
          const [],
      categories: (json['categories'] as List<dynamic>?)
              ?.whereType<Map>()
              .map((e) => Category.fromJson(Map<String, dynamic>.from(e)))
              .toList() ??
          const [],
      tags: (json['tags'] as List<dynamic>?)
              ?.whereType<Map>()
              .map((e) => RecipeTag.fromJson(Map<String, dynamic>.from(e)))
              .toList() ??
          const [],
    );
  }

  /// Распознаёт `.chefcard` JSON. Возвращает null, если это не карточка рецепта (например, полный бэкап).
  static RecipeCardPayload? tryParse(String raw) {
    final trimmed = raw.trim();
    if (!trimmed.startsWith('{')) return null;
    try {
      final decoded = jsonDecode(trimmed);
      if (decoded is! Map<String, dynamic>) return null;
      if (decoded['payloadType']?.toString() != payloadTypeValue) return null;
      if (decoded['recipe'] is! Map) return null;
      return RecipeCardPayload.fromJson(decoded);
    } catch (_) {
      return null;
    }
  }
}
