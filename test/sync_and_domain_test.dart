import 'dart:convert';

import 'package:chef_recipe_box/data/seed_data.dart';
import 'package:chef_recipe_box/models/backup_payload.dart';
import 'package:chef_recipe_box/models/category.dart';
import 'package:chef_recipe_box/models/chef_note.dart';
import 'package:chef_recipe_box/models/ingredient.dart';
import 'package:chef_recipe_box/models/kitchen_timer.dart';
import 'package:chef_recipe_box/models/meal_plan_entry.dart';
import 'package:chef_recipe_box/models/nutrition_info.dart';
import 'package:chef_recipe_box/models/recipe.dart';
import 'package:chef_recipe_box/models/recipe_step.dart';
import 'package:chef_recipe_box/models/recipe_tag.dart';
import 'package:chef_recipe_box/models/shopping_item.dart';
import 'package:chef_recipe_box/providers/app_provider.dart';
import 'package:chef_recipe_box/services/google_drive_sync_service.dart';
import 'package:chef_recipe_box/services/timer_service.dart';
import 'package:chef_recipe_box/utils/formatters.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('ChefBookBackupPayload — JSON round-trip serialization', () {
    test('serializes and deserializes full payload including sub-recipes and photoBase64', () {
      final now = DateTime.utc(2026, 5, 10, 14, 30, 0);
      final base64Sample = base64Encode(utf8.encode('fake-png-bytes'));

      final prep = Recipe(
        id: 'prep_demi',
        title: 'Соус Демиглас',
        description: 'Классический базовый соус',
        categoryIds: const ['cat_prep', 'cat_sauces'],
        tagIds: const ['tag_chef'],
        photoBase64: base64Sample,
        prepTimeMinutes: 20,
        cookTimeMinutes: 180,
        servings: 10,
        targetYieldGrams: 500,
        isPrep: true,
        ingredients: const [
          Ingredient(id: 'd1', name: 'Говядина вырезка', amount: 1000, unit: 'г'),
        ],
        steps: const [
          RecipeStep(id: 'ds1', order: 1, instruction: 'Уваривать 3 часа', timerSeconds: 10800),
        ],
        createdAt: now,
        updatedAt: now,
      );

      final mainDish = Recipe(
        id: 'recipe_steak',
        title: 'Стейк с демигласом',
        categoryIds: const ['cat_mains'],
        tagIds: const ['tag_chef'],
        servings: 2,
        targetYieldGrams: 460,
        isFavorite: true,
        ingredients: const [
          Ingredient(id: 's1', name: 'Говядина вырезка', amount: 400, unit: 'г'),
          Ingredient(
            id: 's2',
            name: 'Соус Демиглас',
            amount: 60,
            unit: 'г',
            subRecipeId: 'prep_demi',
          ),
        ],
        manualNutritionOverride: const NutritionInfo(
          calories: 210,
          protein: 22,
          fat: 12,
          carbs: 3,
        ),
        createdAt: now,
        updatedAt: now,
      );

      final payload = ChefBookBackupPayload(
        schemaVersion: 1,
        exportedAt: now,
        appVersion: '1.0.0',
        recipes: [prep, mainDish],
        categories: const [
          Category(id: 'cat_custom', name: 'Гриль', iconName: 'outdoor_grill', colorValue: 0xFFF06A3E),
        ],
        tags: const [
          RecipeTag(id: 'tag_custom', name: 'Сезонное', colorValue: 0xFF2DD4BF),
        ],
        shoppingItems: const [
          ShoppingItem(
            id: 'shop_1',
            name: 'Говядина вырезка',
            amount: 1400,
            unit: 'г',
            category: 'Мясо и рыба',
            recipeId: 'recipe_steak',
            recipeTitle: 'Стейк с демигласом',
          ),
        ],
        mealPlanEntries: [
          MealPlanEntry(
            id: 'mp_1',
            date: DateTime(2026, 5, 11),
            mealType: MealType.dinner,
            recipeId: 'recipe_steak',
            servings: 4,
            note: 'Для банкета',
          ),
        ],
        notes: [
          ChefNote(
            id: 'note_1',
            title: 'Температура стейка',
            content: 'Medium Rare = 54°C в центре',
            tag: 'Температуры',
            isPinned: true,
            linkedRecipeId: 'recipe_steak',
            createdAt: now,
            updatedAt: now,
          ),
        ],
        deletedIds: {
          'recipes': {'old_recipe': now.toIso8601String()},
        },
      );

      final encoded = jsonEncode(payload.toJson());
      final restored = ChefBookBackupPayload.fromJson(
        jsonDecode(encoded) as Map<String, dynamic>,
      );

      expect(restored.schemaVersion, 1);
      expect(restored.exportedAt, now);
      expect(restored.recipes.length, 2);
      expect(restored.recipes[0].photoBase64, base64Sample);
      expect(restored.recipes[0].isPrep, isTrue);
      expect(restored.recipes[1].ingredients[1].subRecipeId, 'prep_demi');
      expect(restored.recipes[1].manualNutritionOverride?.calories, 210);
      expect(restored.categories.single.name, 'Гриль');
      expect(restored.tags.single.name, 'Сезонное');
      expect(restored.shoppingItems.single.amount, 1400);
      expect(restored.mealPlanEntries.single.mealType, MealType.dinner);
      expect(restored.mealPlanEntries.single.servings, 4);
      expect(restored.notes.single.isPinned, isTrue);
      expect(restored.deletedIds['recipes']?['old_recipe'], now.toIso8601String());
    });
  });

  group('GoogleDriveSyncService.mergePayloads — LWW & tombstones', () {
    test('merges by updatedAt LWW and honors tombstones unless resurrected later', () {
      final t1 = DateTime.utc(2026, 5, 1, 10, 0);
      final t2 = DateTime.utc(2026, 5, 1, 12, 0);
      final t3 = DateTime.utc(2026, 5, 1, 14, 0);

      final localSharedOlder = Recipe(
        id: 'r_shared',
        title: 'Борщ (старый локальный)',
        createdAt: t1,
        updatedAt: t1,
      );
      final remoteSharedNewer = Recipe(
        id: 'r_shared',
        title: 'Борщ (обновлённый из облака)',
        createdAt: t1,
        updatedAt: t2,
      );
      final localDeletedOnRemote = Recipe(
        id: 'r_deleted',
        title: 'Удалённый на другом устройстве',
        createdAt: t1,
        updatedAt: t1,
      );
      final localResurrected = Recipe(
        id: 'r_resurrected',
        title: 'Отредактирован позже удаления',
        createdAt: t1,
        updatedAt: t3,
      );
      final remoteOnly = Recipe(
        id: 'r_remote_only',
        title: 'Только в облаке',
        createdAt: t2,
        updatedAt: t2,
      );

      final localNoteNewer = ChefNote(
        id: 'n_1',
        title: 'Локальная новая заметка',
        content: 'v2',
        createdAt: t1,
        updatedAt: t3,
      );
      final remoteNoteOlder = ChefNote(
        id: 'n_1',
        title: 'Облачная старая заметка',
        content: 'v1',
        createdAt: t1,
        updatedAt: t1,
      );

      final local = ChefBookBackupPayload(
        exportedAt: t2,
        recipes: [localSharedOlder, localDeletedOnRemote, localResurrected],
        categories: const [
          Category(id: 'c_keep', name: 'Локальная', iconName: 'star', colorValue: 0xFFFFFFFF),
          Category(id: 'c_del', name: 'Удалить', iconName: 'star', colorValue: 0xFFFFFFFF),
        ],
        tags: const [],
        shoppingItems: const [
          ShoppingItem(id: 'sh_1', name: 'Лук', amount: 200, unit: 'г'),
        ],
        mealPlanEntries: const [],
        notes: [localNoteNewer],
        deletedIds: const {},
      );

      final remote = ChefBookBackupPayload(
        exportedAt: t3,
        recipes: [remoteSharedNewer, remoteOnly],
        categories: const [
          Category(id: 'c_remote', name: 'Облачная', iconName: 'star', colorValue: 0xFFFFFFFF),
        ],
        tags: const [],
        shoppingItems: const [
          ShoppingItem(id: 'sh_2', name: 'Морковь', amount: 300, unit: 'г'),
        ],
        mealPlanEntries: const [],
        notes: [remoteNoteOlder],
        deletedIds: {
          'recipes': {
            'r_deleted': t2.toIso8601String(),
            'r_resurrected': t2.toIso8601String(),
          },
          'categories': {
            'c_del': t2.toIso8601String(),
          },
        },
      );

      final merged = GoogleDriveSyncService.mergePayloads(
        local: local,
        remote: remote,
      );

      final recipesById = {for (final r in merged.recipes) r.id: r};
      expect(recipesById['r_shared']?.title, 'Борщ (обновлённый из облака)');
      expect(recipesById.containsKey('r_deleted'), isFalse);
      expect(recipesById['r_resurrected']?.title, 'Отредактирован позже удаления');
      expect(recipesById['r_remote_only']?.title, 'Только в облаке');

      // Note LWW: local t3 beats remote t1
      expect(merged.notes.single.title, 'Локальная новая заметка');

      // Categories union + tombstone deletion
      final catIds = merged.categories.map((c) => c.id).toSet();
      expect(catIds, containsAll(['c_keep', 'c_remote']));
      expect(catIds.contains('c_del'), isFalse);

      // Shopping union
      expect(merged.shoppingItems.length, 2);
    });
  });

  group('TimerService — multi-timer lifecycle & completion', () {
    late TimerService timerService;

    setUp(() {
      timerService = TimerService();
    });

    tearDown(() {
      timerService.dispose();
    });

    test('supports multiple timers: start, pause, resume, +1 min, reset, remove', () {
      final t1 = timerService.startNewTimer(
        label: 'Шаг 1',
        durationSeconds: 300,
        recipeId: 'r1',
        recipeTitle: 'Баклажан мисо',
      );
      final t2 = timerService.startNewTimer(
        label: 'Шаг 2',
        durationSeconds: 120,
        recipeId: 'r2',
      );

      expect(timerService.timers.length, 2);
      expect(t1.isRunning, isTrue);
      expect(t2.isRunning, isTrue);

      // Pause t1
      timerService.toggleStartPause(t1.id);
      final paused = timerService.timers.firstWhere((t) => t.id == t1.id);
      expect(paused.isRunning, isFalse);
      expect(paused.targetEndTime, isNull);

      // Resume t1
      timerService.toggleStartPause(t1.id);
      final resumed = timerService.timers.firstWhere((t) => t.id == t1.id);
      expect(resumed.isRunning, isTrue);
      expect(resumed.targetEndTime, isNotNull);

      // +1 min (+60s)
      timerService.addSeconds(t2.id, 60);
      final extended = timerService.timers.firstWhere((t) => t.id == t2.id);
      expect(extended.remainingSeconds, 180);
      expect(extended.totalSeconds, 180);

      // Reset t2
      timerService.resetTimer(t2.id);
      final reset = timerService.timers.firstWhere((t) => t.id == t2.id);
      expect(reset.isRunning, isFalse);
      expect(reset.remainingSeconds, 180);

      // Remove t1
      timerService.removeTimer(t1.id);
      expect(timerService.timers.length, 1);
      expect(timerService.timers.single.id, t2.id);
    });

    test('emits onTimerFinished when countdown reaches zero and restores expired timers', () async {
      final finishedFuture = timerService.onTimerFinished.first;
      final t = timerService.startNewTimer(label: 'Быстрый', durationSeconds: 1);

      final finished = await finishedFuture.timeout(const Duration(seconds: 4));
      expect(finished.id, t.id);
      expect(finished.isFinished, isTrue);
      expect(finished.isRunning, isFalse);
      expect(finished.remainingSeconds, 0);

      // Restore mixed timers (one past targetEndTime, one future)
      final now = DateTime.now().toUtc();
      timerService.restoreTimers([
        KitchenTimer(
          id: 'expired',
          label: 'Истёкший',
          totalSeconds: 60,
          remainingSeconds: 10,
          isRunning: true,
          targetEndTime: now.subtract(const Duration(seconds: 5)),
        ),
        KitchenTimer(
          id: 'active',
          label: 'Активный',
          totalSeconds: 120,
          remainingSeconds: 100,
          isRunning: true,
          targetEndTime: now.add(const Duration(seconds: 50)),
        ),
      ]);

      final exp = timerService.timers.firstWhere((e) => e.id == 'expired');
      final act = timerService.timers.firstWhere((e) => e.id == 'active');
      expect(exp.isFinished, isTrue);
      expect(exp.remainingSeconds, 0);
      expect(act.isRunning, isTrue);
      expect(act.remainingSeconds, inInclusiveRange(48, 50));
    });
  });

  group('AppProvider — scaling, shopping list, calendar bulk add, notes CRUD', () {
    late AppProvider provider;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      provider = AppProvider();
      await provider.initialize(systemLanguageCode: 'ru');
    });

    tearDown(() {
      provider.dispose();
    });

    test('seeds 8 recipes and supports tech-card scaling by portions and target total weight', () {
      expect(provider.isReady, isTrue);
      expect(provider.recipes.length, ChefSeedData.buildSeedRecipes().length);

      final eggplant = provider.getRecipeById('recipe_miso_eggplant')!;
      final nut = provider.calculateNutrition(eggplant);

      // Base: 2 servings, targetYieldGrams = 540, eggplant = 460g
      expect(eggplant.servings, 2);
      expect(nut.effectiveYieldGrams, 540);

      // Scale by portions: 2 -> 6 servings (scaleFactor = 3.0)
      final portionScale = 6 / eggplant.servings;
      final scaledEggplantG = eggplant.ingredients.first.amount * portionScale;
      expect(scaledEggplantG, closeTo(1380, 0.01));
      expect(ChefFormatters.formatAmount(scaledEggplantG, 'г'), '1380 г');
      expect(nut.total.scale(portionScale).calories, closeTo(nut.total.calories * 3, 0.1));

      // Scale by target total weight: 540g -> 1080g (scaleFactor = 2.0)
      final weightScale = 1080.0 / nut.effectiveYieldGrams;
      expect(weightScale, closeTo(2.0, 0.001));
      expect(eggplant.ingredients.first.amount * weightScale, closeTo(920, 0.01));
    });

    test('aggregates scaled recipe ingredients into shopping list and sums duplicates', () async {
      final eggplant = provider.getRecipeById('recipe_miso_eggplant')!;
      // Seed shopping already contains Баклажан 500 г (unchecked)
      final initialCount = provider.shoppingItems.length;

      final added = await provider.addIngredientsToShoppingList(
        recipe: eggplant,
        ingredients: eggplant.ingredients,
        scaleFactor: 2.0, // 460 * 2 = 920 г Баклажан -> 500 + 920 = 1420 г
      );

      expect(added, eggplant.ingredients.length);
      final eggplantShop = provider.shoppingItems.firstWhere(
        (i) => i.name == 'Баклажан' && i.unit == 'г',
      );
      expect(eggplantShop.amount, closeTo(1420, 0.01));
      // One ingredient merged into existing Баклажан, remaining 5 added
      expect(provider.shoppingItems.length, initialCount + eggplant.ingredients.length - 1);

      // Mark checked and clear checked
      await provider.toggleShoppingItem(eggplantShop.id);
      expect(
        provider.shoppingItems.firstWhere((i) => i.id == eggplantShop.id).isChecked,
        isTrue,
      );
      await provider.clearCheckedShoppingItems();
      expect(provider.shoppingItems.any((i) => i.id == eggplantShop.id), isFalse);
    });

    test('sendMealPlanRangeToShopping bulk-adds scaled ingredients for entries in date range', () async {
      // Clear existing shopping list first
      for (final item in List<ShoppingItem>.from(provider.shoppingItems)) {
        await provider.removeShoppingItem(item.id);
      }
      expect(provider.shoppingItems, isEmpty);

      final day = DateTime(2026, 6, 15);
      final entry = MealPlanEntry(
        id: 'mp_test_1',
        date: day,
        mealType: MealType.lunch,
        recipeId: 'prep_miso_glaze', // base 6 servings, 120g miso paste
        servings: 12, // 2x scale -> 240g miso paste
      );
      await provider.addMealPlanEntry(entry);
      expect(provider.entriesForDate(day).length, 1);

      final totalAdded = await provider.sendMealPlanRangeToShopping(day, day);
      expect(totalAdded, 6);

      final misoItem = provider.shoppingItems.firstWhere(
        (i) => i.name == 'Паста мисо',
      );
      expect(misoItem.amount, closeTo(240, 0.01));
    });

    test('supports ChefNote CRUD and pinning', () async {
      final now = DateTime.now().toUtc();
      final note = ChefNote(
        id: 'note_qa_1',
        title: 'Карамелизация сахара',
        content: 'Сухая карамель при 165°C',
        tag: 'Кондитерка',
        isPinned: false,
        createdAt: now,
        updatedAt: now,
      );

      await provider.saveNote(note);
      expect(provider.notes.any((n) => n.id == 'note_qa_1'), isTrue);

      await provider.toggleNotePin('note_qa_1');
      expect(
        provider.notes.firstWhere((n) => n.id == 'note_qa_1').isPinned,
        isTrue,
      );

      await provider.saveNote(note.copyWith(content: 'Обновлённый текст', isPinned: true));
      expect(
        provider.notes.firstWhere((n) => n.id == 'note_qa_1').content,
        'Обновлённый текст',
      );

      await provider.deleteNote('note_qa_1');
      expect(provider.notes.any((n) => n.id == 'note_qa_1'), isFalse);
    });

    test('exportBackupJsonPretty and importBackupJson round-trip cleanly', () async {
      final exported = provider.exportBackupJsonPretty();
      final originalCount = provider.recipes.length;

      // Delete one recipe, then re-import with merge=false to restore full snapshot
      await provider.deleteRecipe('prep_crab_sauce');
      expect(provider.recipes.length, originalCount - 1);

      final restoreRes = await provider.importBackupJson(exported, merge: false);
      expect(restoreRes.success, isTrue);
      expect(provider.recipes.length, originalCount);
      expect(provider.getRecipeById('prep_crab_sauce'), isNotNull);
    });
  });
}
