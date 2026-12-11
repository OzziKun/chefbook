import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/app_settings.dart';
import '../models/backup_payload.dart';
import '../models/category.dart';
import '../models/chef_note.dart';
import '../models/kitchen_timer.dart';
import '../models/meal_plan_entry.dart';
import '../models/nutrition_info.dart';
import '../models/recipe.dart';
import '../models/recipe_book.dart';
import '../models/recipe_tag.dart';
import '../models/shopping_item.dart';

/// Кроссплатформенный репозиторий JSON поверх SharedPreferences (Android + Web)
class StorageRepository {
  static const int currentSchemaVersion = 1;

  static const _kSchemaVersion = 'chefbook_schema_version';
  static const _kInitialized = 'chefbook_initialized_v1';
  static const _kRecipes = 'chefbook_recipes_v1';
  static const _kBooks = 'chefbook_books_v1';
  static const _kCategories = 'chefbook_categories_v1';
  static const _kTags = 'chefbook_tags_v1';
  static const _kShopping = 'chefbook_shopping_v1';
  static const _kMealPlan = 'chefbook_meal_plan_v1';
  static const _kNotes = 'chefbook_notes_v1';
  static const _kTimers = 'chefbook_timers_v1';
  static const _kSettings = 'chefbook_settings_v1';
  static const _kDeletedIds = 'chefbook_deleted_ids_v1';
  static const _kCustomNutrition = 'chefbook_custom_nutrition_v1';

  SharedPreferences? _prefs;

  Future<SharedPreferences> _ensurePrefs() async {
    _prefs ??= await SharedPreferences.getInstance();
    return _prefs!;
  }

  Future<bool> isInitialized() async {
    final prefs = await _ensurePrefs();
    return prefs.getBool(_kInitialized) ?? false;
  }

  Future<void> markInitialized() async {
    final prefs = await _ensurePrefs();
    await prefs.setInt(_kSchemaVersion, currentSchemaVersion);
    await prefs.setBool(_kInitialized, true);
  }

  Future<List<Recipe>> loadRecipes() async {
    final prefs = await _ensurePrefs();
    final raw = prefs.getString(_kRecipes);
    if (raw == null || raw.isEmpty) return [];
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .whereType<Map>()
          .map((e) => Recipe.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<bool> saveRecipes(List<Recipe> recipes) async {
    try {
      final prefs = await _ensurePrefs();
      final encoded = jsonEncode(recipes.map((e) => e.toJson()).toList());
      return await prefs.setString(_kRecipes, encoded);
    } catch (_) {
      return false;
    }
  }

  Future<List<RecipeBook>> loadBooks() async {
    final prefs = await _ensurePrefs();
    final raw = prefs.getString(_kBooks);
    if (raw == null || raw.isEmpty) return [];
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .whereType<Map>()
          .map((e) => RecipeBook.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<bool> saveBooks(List<RecipeBook> books) async {
    try {
      final prefs = await _ensurePrefs();
      return await prefs.setString(
        _kBooks,
        jsonEncode(books.map((e) => e.toJson()).toList()),
      );
    } catch (_) {
      return false;
    }
  }

  Future<List<Category>> loadCategories() async {
    final prefs = await _ensurePrefs();
    final raw = prefs.getString(_kCategories);
    if (raw == null || raw.isEmpty) return [];
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .whereType<Map>()
          .map((e) => Category.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<bool> saveCategories(List<Category> categories) async {
    try {
      final prefs = await _ensurePrefs();
      return await prefs.setString(
        _kCategories,
        jsonEncode(categories.map((e) => e.toJson()).toList()),
      );
    } catch (_) {
      return false;
    }
  }

  Future<List<RecipeTag>> loadTags() async {
    final prefs = await _ensurePrefs();
    final raw = prefs.getString(_kTags);
    if (raw == null || raw.isEmpty) return [];
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .whereType<Map>()
          .map((e) => RecipeTag.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<bool> saveTags(List<RecipeTag> tags) async {
    try {
      final prefs = await _ensurePrefs();
      return await prefs.setString(
        _kTags,
        jsonEncode(tags.map((e) => e.toJson()).toList()),
      );
    } catch (_) {
      return false;
    }
  }

  Future<List<ShoppingItem>> loadShoppingItems() async {
    final prefs = await _ensurePrefs();
    final raw = prefs.getString(_kShopping);
    if (raw == null || raw.isEmpty) return [];
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .whereType<Map>()
          .map((e) => ShoppingItem.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<bool> saveShoppingItems(List<ShoppingItem> items) async {
    try {
      final prefs = await _ensurePrefs();
      return await prefs.setString(
        _kShopping,
        jsonEncode(items.map((e) => e.toJson()).toList()),
      );
    } catch (_) {
      return false;
    }
  }

  Future<List<MealPlanEntry>> loadMealPlan() async {
    final prefs = await _ensurePrefs();
    final raw = prefs.getString(_kMealPlan);
    if (raw == null || raw.isEmpty) return [];
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .whereType<Map>()
          .map((e) => MealPlanEntry.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<bool> saveMealPlan(List<MealPlanEntry> entries) async {
    try {
      final prefs = await _ensurePrefs();
      return await prefs.setString(
        _kMealPlan,
        jsonEncode(entries.map((e) => e.toJson()).toList()),
      );
    } catch (_) {
      return false;
    }
  }

  Future<List<ChefNote>> loadNotes() async {
    final prefs = await _ensurePrefs();
    final raw = prefs.getString(_kNotes);
    if (raw == null || raw.isEmpty) return [];
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .whereType<Map>()
          .map((e) => ChefNote.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<bool> saveNotes(List<ChefNote> notes) async {
    try {
      final prefs = await _ensurePrefs();
      return await prefs.setString(
        _kNotes,
        jsonEncode(notes.map((e) => e.toJson()).toList()),
      );
    } catch (_) {
      return false;
    }
  }

  Future<List<KitchenTimer>> loadTimers() async {
    final prefs = await _ensurePrefs();
    final raw = prefs.getString(_kTimers);
    if (raw == null || raw.isEmpty) return [];
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .whereType<Map>()
          .map((e) => KitchenTimer.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<bool> saveTimers(List<KitchenTimer> timers) async {
    try {
      final prefs = await _ensurePrefs();
      return await prefs.setString(
        _kTimers,
        jsonEncode(timers.map((e) => e.toJson()).toList()),
      );
    } catch (_) {
      return false;
    }
  }

  Future<bool> hasStoredSettings() async {
    final prefs = await _ensurePrefs();
    final raw = prefs.getString(_kSettings);
    return raw != null && raw.isNotEmpty;
  }

  Future<AppSettings> loadSettings() async {
    final prefs = await _ensurePrefs();
    final raw = prefs.getString(_kSettings);
    if (raw == null || raw.isEmpty) return const AppSettings();
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return AppSettings.fromJson(decoded);
    } catch (_) {
      return const AppSettings();
    }
  }

  Future<bool> saveSettings(AppSettings settings) async {
    try {
      final prefs = await _ensurePrefs();
      return await prefs.setString(_kSettings, jsonEncode(settings.toJson()));
    } catch (_) {
      return false;
    }
  }

  Future<Map<String, Map<String, String>>> loadDeletedIds() async {
    final prefs = await _ensurePrefs();
    final raw = prefs.getString(_kDeletedIds);
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final result = <String, Map<String, String>>{};
      for (final entry in decoded.entries) {
        if (entry.value is Map) {
          result[entry.key] = (entry.value as Map).map(
            (k, v) => MapEntry(k.toString(), v.toString()),
          );
        }
      }
      return result;
    } catch (_) {
      return {};
    }
  }

  Future<bool> saveDeletedIds(Map<String, Map<String, String>> deletedIds) async {
    try {
      final prefs = await _ensurePrefs();
      return await prefs.setString(_kDeletedIds, jsonEncode(deletedIds));
    } catch (_) {
      return false;
    }
  }

  Future<Map<String, NutritionInfo>> loadCustomNutrition() async {
    final prefs = await _ensurePrefs();
    final raw = prefs.getString(_kCustomNutrition);
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final result = <String, NutritionInfo>{};
      for (final entry in decoded.entries) {
        if (entry.value is Map) {
          result[entry.key] = NutritionInfo.fromJson(
            Map<String, dynamic>.from(entry.value as Map),
          );
        }
      }
      return result;
    } catch (_) {
      return {};
    }
  }

  Future<bool> saveCustomNutrition(Map<String, NutritionInfo> map) async {
    try {
      final prefs = await _ensurePrefs();
      final encoded = jsonEncode(
        map.map((k, v) => MapEntry(k, v.toJson())),
      );
      return await prefs.setString(_kCustomNutrition, encoded);
    } catch (_) {
      return false;
    }
  }

  Future<void> saveFullPayload(ChefBookBackupPayload payload) async {
    await saveRecipes(payload.recipes);
    if (payload.books.isNotEmpty) {
      await saveBooks(payload.books);
    }
    await saveCategories(payload.categories);
    await saveTags(payload.tags);
    await saveShoppingItems(payload.shoppingItems);
    await saveMealPlan(payload.mealPlanEntries);
    await saveNotes(payload.notes);
    await saveDeletedIds(payload.deletedIds);
    await markInitialized();
  }
}
