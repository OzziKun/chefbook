import 'dart:convert';

import 'package:chef_recipe_box/models/app_settings.dart';
import 'package:chef_recipe_box/models/backup_payload.dart';
import 'package:chef_recipe_box/models/recipe.dart';
import 'package:chef_recipe_box/models/recipe_book.dart';
import 'package:chef_recipe_box/providers/app_provider.dart';
import 'package:chef_recipe_box/services/google_drive_sync_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Recipe _r(String id, {String? bookId, List<String> cats = const [], bool fav = false}) {
  final now = DateTime.utc(2026, 1, 1);
  return Recipe(
    id: id,
    title: 'T $id',
    bookId: bookId,
    categoryIds: cats,
    isFavorite: fav,
    createdAt: now,
    updatedAt: now,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('ChefBook v1.4.0 — Books', () {
    test('RecipeBook JSON round-trip & Recipe.bookId', () {
      final b = RecipeBook.defaultFuji();
      final back = RecipeBook.fromJson(
        jsonDecode(jsonEncode(b.toJson())) as Map<String, dynamic>,
      );
      expect(back.id, RecipeBook.fujiId);
      expect(back.hiddenFromOverview, isTrue);

      final r = _r('a', bookId: 'book_x');
      final r2 = Recipe.fromJson(jsonDecode(jsonEncode(r.toJson())));
      expect(r2.effectiveBookId, 'book_x');
      expect(_r('b').effectiveBookId, RecipeBook.personalId);
    });

    test('Fresh DB has default Home book only; HomeFeedMode defaults to favorites', () async {
      final app = AppProvider();
      await app.initialize(systemLanguageCode: 'ru');
      expect(app.books.any((b) => b.id == RecipeBook.personalId), isTrue);
      expect(app.settings.homeFeedMode, HomeFeedMode.favorites);
      final home = app.homeFeedRecipes;
      expect(home.every((r) => r.isFavorite), isTrue);
    });

    test('Fuji recipes are migrated into hidden Fuji book and excluded from overview', () async {
      final app = AppProvider();
      await app.initialize(systemLanguageCode: 'ru');
      final payload = ChefBookBackupPayload(
        schemaVersion: 1,
        exportedAt: DateTime.now().toUtc(),
        appVersion: '1.3.0',
        recipes: [
          _r('f1', cats: ['cat_fuji'], fav: true),
          _r('h1', fav: true),
        ],
        categories: const [],
        tags: const [],
        shoppingItems: const [],
        mealPlanEntries: const [],
        notes: const [],
      );
      final res = await app.importBackupJson(jsonEncode(payload.toJson()), merge: false);
      expect(res.success, isTrue);

      expect(app.getRecipeById('f1')!.effectiveBookId, RecipeBook.fujiId);
      expect(app.getBookById(RecipeBook.fujiId)!.hiddenFromOverview, isTrue);
      expect(app.homeFeedRecipes.map((r) => r.id), contains('h1'));
      expect(app.homeFeedRecipes.map((r) => r.id), isNot(contains('f1')));

      app.selectBook(RecipeBook.fujiId);
      expect(app.filteredRecipes.map((r) => r.id), ['f1']);

      app.selectBook(null);
      await app.toggleBookHiddenFromOverview(RecipeBook.fujiId);
      expect(app.homeFeedRecipes.map((r) => r.id), contains('f1'));
    });

    test('Import with targetBookId reassigns recipes; books merge by LWW', () async {
      final app = AppProvider();
      await app.initialize(systemLanguageCode: 'ru');
      final payload = ChefBookBackupPayload(
        schemaVersion: 1,
        exportedAt: DateTime.now().toUtc(),
        appVersion: '1.4.0',
        recipes: [_r('x1')],
        categories: const [],
        tags: const [],
        shoppingItems: const [],
        mealPlanEntries: const [],
        notes: const [],
      );
      final now = DateTime.now().toUtc();
      await app.saveBook(RecipeBook(
        id: 'book_cafe',
        name: 'Cafe',
        createdAt: now,
        updatedAt: now,
      ));
      await app.importBackupJson(
        jsonEncode(payload.toJson()),
        merge: true,
        targetBookId: 'book_cafe',
      );
      expect(app.getRecipeById('x1')!.effectiveBookId, 'book_cafe');

      final local = app.buildBackupPayload();
      final older = RecipeBook(
        id: 'book_cafe',
        name: 'Old',
        createdAt: now,
        updatedAt: now.subtract(const Duration(days: 1)),
      );
      final remote = ChefBookBackupPayload(
        schemaVersion: 1,
        exportedAt: now,
        appVersion: '1.4.0',
        recipes: const [],
        books: [older],
        categories: const [],
        tags: const [],
        shoppingItems: const [],
        mealPlanEntries: const [],
        notes: const [],
      );
      final merged = GoogleDriveSyncService.mergePayloads(local: local, remote: remote);
      expect(merged.books.firstWhere((b) => b.id == 'book_cafe').name, 'Cafe');
    });
  });
}
