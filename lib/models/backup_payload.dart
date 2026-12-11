import 'category.dart';
import 'chef_note.dart';
import 'meal_plan_entry.dart';
import 'recipe.dart';
import 'recipe_book.dart';
import 'recipe_tag.dart';
import 'shopping_item.dart';

/// Полный снапшот данных ChefBook для Google Drive и локального JSON-бэкапа
class ChefBookBackupPayload {
  final int schemaVersion;
  final DateTime exportedAt;
  final String appVersion;
  final List<Recipe> recipes;
  final List<RecipeBook> books;
  final List<Category> categories;
  final List<RecipeTag> tags;
  final List<ShoppingItem> shoppingItems;
  final List<MealPlanEntry> mealPlanEntries;
  final List<ChefNote> notes;
  final Map<String, Map<String, String>> deletedIds;
  final Map<String, dynamic>? safeSettings;

  const ChefBookBackupPayload({
    this.schemaVersion = 1,
    required this.exportedAt,
    this.appVersion = '1.0.0',
    required this.recipes,
    this.books = const [],
    required this.categories,
    required this.tags,
    required this.shoppingItems,
    required this.mealPlanEntries,
    required this.notes,
    this.deletedIds = const {},
    this.safeSettings,
  });

  Map<String, dynamic> toJson() => {
        'schemaVersion': schemaVersion,
        'exportedAt': exportedAt.toUtc().toIso8601String(),
        'appVersion': appVersion,
        'recipes': recipes.map((e) => e.toJson()).toList(),
        if (books.isNotEmpty) 'books': books.map((e) => e.toJson()).toList(),
        'categories': categories.map((e) => e.toJson()).toList(),
        'tags': tags.map((e) => e.toJson()).toList(),
        'shoppingItems': shoppingItems.map((e) => e.toJson()).toList(),
        'mealPlanEntries': mealPlanEntries.map((e) => e.toJson()).toList(),
        'notes': notes.map((e) => e.toJson()).toList(),
        'deletedIds': deletedIds,
        if (safeSettings != null && safeSettings!.isNotEmpty)
          'safeSettings': safeSettings,
      };

  factory ChefBookBackupPayload.fromJson(Map<String, dynamic> json) {
    final rawDeleted = json['deletedIds'];
    final Map<String, Map<String, String>> parsedDeleted = {};
    if (rawDeleted is Map) {
      for (final entry in rawDeleted.entries) {
        final key = entry.key.toString();
        final value = entry.value;
        if (value is Map) {
          parsedDeleted[key] = value.map(
            (k, v) => MapEntry(k.toString(), v.toString()),
          );
        }
      }
    }
    final rawSafeSettings = json['safeSettings'];
    final Map<String, dynamic>? parsedSafeSettings = rawSafeSettings is Map
        ? Map<String, dynamic>.from(rawSafeSettings)
        : null;

    return ChefBookBackupPayload(
      schemaVersion: (json['schemaVersion'] as num?)?.toInt() ?? 1,
      exportedAt:
          DateTime.tryParse(json['exportedAt']?.toString() ?? '')?.toUtc() ??
              DateTime.now().toUtc(),
      appVersion: json['appVersion']?.toString() ?? '1.0.0',
      recipes: (json['recipes'] as List<dynamic>?)
              ?.whereType<Map>()
              .map((e) => Recipe.fromJson(Map<String, dynamic>.from(e)))
              .toList() ??
          const [],
      books: (json['books'] as List<dynamic>?)
              ?.whereType<Map>()
              .map((e) => RecipeBook.fromJson(Map<String, dynamic>.from(e)))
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
      shoppingItems: (json['shoppingItems'] as List<dynamic>?)
              ?.whereType<Map>()
              .map((e) => ShoppingItem.fromJson(Map<String, dynamic>.from(e)))
              .toList() ??
          const [],
      mealPlanEntries: (json['mealPlanEntries'] as List<dynamic>?)
              ?.whereType<Map>()
              .map((e) => MealPlanEntry.fromJson(Map<String, dynamic>.from(e)))
              .toList() ??
          const [],
      notes: (json['notes'] as List<dynamic>?)
              ?.whereType<Map>()
              .map((e) => ChefNote.fromJson(Map<String, dynamic>.from(e)))
              .toList() ??
          const [],
      deletedIds: parsedDeleted,
      safeSettings: parsedSafeSettings,
    );
  }
}

/// Результат синхронизации или импорта бэкапа
class SyncResult {
  final bool success;
  final String message;
  final int recipesMerged;
  final int notesMerged;
  final DateTime timestamp;
  final ChefBookBackupPayload? mergedPayload;

  const SyncResult({
    required this.success,
    required this.message,
    this.recipesMerged = 0,
    this.notesMerged = 0,
    required this.timestamp,
    this.mergedPayload,
  });
}
