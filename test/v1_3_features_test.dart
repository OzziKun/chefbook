import 'dart:convert';

import 'package:chef_recipe_box/data/nutrition_database.dart';
import 'package:chef_recipe_box/data/seed_data.dart';
import 'package:chef_recipe_box/models/app_settings.dart';
import 'package:chef_recipe_box/models/backup_payload.dart';
import 'package:chef_recipe_box/models/ingredient.dart';
import 'package:chef_recipe_box/models/recipe.dart';
import 'package:chef_recipe_box/models/recipe_card_payload.dart';
import 'package:chef_recipe_box/models/recipe_step.dart';
import 'package:chef_recipe_box/providers/app_provider.dart';
import 'package:chef_recipe_box/screens/recipe_preview_screen.dart';
import 'package:chef_recipe_box/services/free_translation_service.dart';
import 'package:chef_recipe_box/services/nutrition_service.dart';
import 'package:chef_recipe_box/services/unit_converter_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('ChefBook v1.3.0 — Localization, Seeds & View Modes', () {
    test('Turkish OS locale defaults to English with full English seed data & Zucchini Brownies', () async {
      final app = AppProvider();
      await app.initialize(systemLanguageCode: 'tr');

      expect(app.settings.localeCode, 'en');
      expect(app.recipes.length, ChefSeedData.buildSeedRecipes(localeCode: 'en').length);

      final brownies = app.getRecipeById('recipe_zucchini_brownies');
      expect(brownies, isNotNull);
      expect(brownies!.title, contains('Zucchini Brownies'));
      expect(brownies.photoUrl, 'asset:assets/images/zucchini_brownies.jpg');
      expect(brownies.servings, 20);

      final eggplant = app.getRecipeById('recipe_miso_eggplant')!;
      expect(eggplant.title, 'Caramelized Miso Eggplant');
      expect(app.notes.first.title, 'Steak Internal Temperatures');
      expect(app.shoppingItems.first.name, 'Eggplant');
    });

    test('Switching locale during onboarding relocalizes untouched seed recipes and notes', () async {
      final app = AppProvider();
      await app.initialize(systemLanguageCode: 'ru');
      expect(app.getRecipeById('recipe_miso_eggplant')!.title, contains('Баклажан'));

      await app.setLocaleCode('en');
      expect(app.settings.localeCode, 'en');
      expect(app.getRecipeById('recipe_miso_eggplant')!.title, 'Caramelized Miso Eggplant');
      expect(app.notes.first.title, 'Steak Internal Temperatures');
    });

    test('Stale remote backup safeSettings does not revert newer local EN locale back to RU', () async {
      final app = AppProvider();
      await app.initialize(systemLanguageCode: 'ru');
      await app.setLocaleCode('en');
      expect(app.settings.localeCode, 'en');

      final olderBackup = ChefBookBackupPayload(
        schemaVersion: 1,
        exportedAt: DateTime.now().toUtc().subtract(const Duration(hours: 2)),
        appVersion: '1.2.4',
        recipes: app.recipes,
        categories: app.categories,
        tags: app.tags,
        shoppingItems: app.shoppingItems,
        mealPlanEntries: app.mealPlanEntries,
        notes: app.notes,
        safeSettings: {
          'localeCode': 'ru',
          'settingsUpdatedAt':
              DateTime.now().toUtc().subtract(const Duration(hours: 2)).toIso8601String(),
        },
      );

      final res = await app.importBackupJson(
        app.exportBackupJsonPretty().replaceFirst('"localeCode": "en"', '"localeCode": "ru"'),
        merge: true,
      );
      expect(res.success, isTrue);
      // Verify older explicit payload keeps EN
      final olderRes = await app.importBackupJson(
        '{"schemaVersion":1,"exportedAt":"${olderBackup.exportedAt.toIso8601String()}","appVersion":"1.2.4","recipes":[],"categories":[],"tags":[],"shoppingItems":[],"mealPlanEntries":[],"notes":[],"safeSettings":{"localeCode":"ru","settingsUpdatedAt":"${olderBackup.exportedAt.toIso8601String()}"}}',
        merge: true,
      );
      expect(olderRes.success, isTrue);
      expect(app.settings.localeCode, 'en');
    });

    test('3-way RecipeViewMode cycles Grid -> List -> Compact -> Grid', () async {
      final app = AppProvider();
      await app.initialize(systemLanguageCode: 'ru');

      expect(app.recipeViewMode, RecipeViewMode.grid);
      app.cycleRecipeViewMode();
      expect(app.recipeViewMode, RecipeViewMode.list);
      app.cycleRecipeViewMode();
      expect(app.recipeViewMode, RecipeViewMode.compact);
      app.cycleRecipeViewMode();
      expect(app.recipeViewMode, RecipeViewMode.grid);
    });
  });

  group('ChefBook v1.3.0 — .chefcard Sharing & Import', () {
    test('buildRecipeCardPayload bundles nested sub-recipes and chef signature, and round-trips cleanly', () async {
      final app = AppProvider();
      await app.initialize(systemLanguageCode: 'ru');
      await app.setChefName('Шеф Александр');

      final eggplant = app.getRecipeById('recipe_miso_eggplant')!;
      final card = await app.buildRecipeCardPayload(eggplant);

      expect(card.displayChefName, 'Шеф Александр');
      expect(card.recipe.id, 'recipe_miso_eggplant');
      expect(card.subRecipes.any((s) => s.id == 'prep_miso_glaze'), isTrue);

      final raw = card.toPrettyJson();
      final parsed = RecipeCardPayload.tryParse(raw);
      expect(parsed, isNotNull);
      expect(parsed!.displayChefName, 'Шеф Александр');
      expect(parsed.subRecipes.length, card.subRecipes.length);
    });

    testWidgets('RecipePreviewScreen.fromChefCard renders chef greeting banner', (tester) async {
      final app = AppProvider();
      await app.initialize(systemLanguageCode: 'ru');
      final eggplant = app.getRecipeById('recipe_miso_eggplant')!;
      final card = RecipeCardPayload(
        sharedByChef: 'Александр',
        sharedAt: DateTime.now().toUtc(),
        recipe: eggplant,
        subRecipes: [app.getRecipeById('prep_miso_glaze')!],
      );

      await tester.pumpWidget(
        ChangeNotifierProvider<AppProvider>.value(
          value: app,
          child: MaterialApp(
            home: RecipePreviewScreen.fromChefCard(card: card),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text('Вы получили техкарту от Шефа «Александр». Приятного аппетита!'),
        findsOneWidget,
      );
    });
  });

  group('ChefBook v1.3.0 — Unit Converter, Translation & Lazy Nutrition DB', () {
    test('UnitConverterService converts grams to cups/tbsp/oz using density and °C <-> °F', () {
      const flour = Ingredient(id: '1', name: 'Мука пшеничная', amount: 130, unit: 'г');
      final res = UnitConverterService.convertIngredient(
        ingredient: flour,
        scaledAmount: 130,
        targetSystem: MeasurementSystem.imperial,
        localeCode: 'en',
      );
      expect(res.unit, anyOf('cup', 'cups'));
      expect(res.displayAmount, isNotEmpty);

      final tempConverted = UnitConverterService.convertStepTemperatures(
        'Разогрейте духовку до 175°C и выпекайте 30 минут.',
        MeasurementSystem.imperial,
      );
      expect(tempConverted, contains('345°F'));
    });

    test('Offline dictionary translator translates RU ingredients and units to EN', () {
      final ruRecipe = ChefSeedData.buildSeedRecipes(localeCode: 'ru')
          .firstWhere((r) => r.id == 'recipe_miso_eggplant');
      expect(UnitConverterService.needsTranslation(ruRecipe, 'en'), isTrue);

      final translated = UnitConverterService.translateIngredientsOffline(
        ruRecipe,
        targetLocale: 'en',
      );
      expect(translated.ingredients.first.unit, 'g');
    });

    test('Lazy expanded nutrition JSON loads 400+ entries including chef ingredients', () async {
      await NutritionDatabase.ensureExtraLoaded();
      expect(NutritionDatabase.allEntries.length, greaterThanOrEqualTo(400));

      final ns = NutritionService();
      expect(ns.findEntry('yuzu juice'), isNotNull);
      expect(ns.findEntry('xanthan gum'), isNotNull);
      expect(ns.findEntry('безглютеновая мука'), isNotNull);
      expect(ns.findEntry('shiitake'), isNotNull);
    });

    test('Editor unit picker & formatters localize units cleanly for EN and RU', () {
      final enUnits = UnitConverterService.editorUnitsForLocale('en');
      expect(enUnits, containsAll(['g', 'kg', 'ml', 'L', 'oz', 'lb', 'cup', 'tbsp', 'tsp', 'pinch', 'to taste']));
      expect(enUnits, isNot(contains('г')));
      expect(enUnits, isNot(contains('щепотка')));

      final ruUnits = UnitConverterService.editorUnitsForLocale('ru');
      expect(ruUnits, containsAll(['г', 'кг', 'мл', 'л', 'ст.л.', 'ч.л.', 'щепотка', 'по вкусу']));

      expect(UnitConverterService.localizeUnit('щепотка', 'en'), 'pinch');
      expect(UnitConverterService.localizeUnit('ст.л.', 'en'), 'tbsp');
      expect(UnitConverterService.localizeUnit('ч.л.', 'en'), 'tsp');
      expect(UnitConverterService.localizeUnit('стакан', 'en'), 'cup');
      expect(UnitConverterService.localizeUnit('pinch', 'ru'), 'щепотка');
    });

    test('FreeTranslationService translates title, description, ingredients, notes, steps & tips without API key', () async {
      final now = DateTime.now().toUtc();
      final recipe = Recipe(
        id: 'r_tr_1',
        title: 'Брауни с цуккини',
        description: 'Нежный шоколадный десерт',
        servings: 4,
        ingredients: const [
          Ingredient(
            id: 'i1',
            name: 'Цуккини',
            amount: 300,
            unit: 'г',
            note: 'натереть на крупной тёрке',
            coldLossPercent: 12,
          ),
          Ingredient(
            id: 'i2',
            name: 'Соус мисо',
            amount: 50,
            unit: 'г',
            note: 'для подачи',
            subRecipeId: 'prep_miso',
          ),
        ],
        steps: const [
          RecipeStep(
            id: 's1',
            order: 1,
            instruction: 'Смешать муку и какао, выпекать 25 минут при 180 °C.',
            timerSeconds: 1500,
            tip: 'Не открывайте духовку первые 15 минут',
          ),
        ],
        createdAt: now,
        updatedAt: now,
      );

      final fakeMap = {
        'Брауни с цуккини': 'Zucchini Brownies',
        'Нежный шоколадный десерт': 'Tender chocolate dessert',
        'Цуккини': 'Zucchini',
        'натереть на крупной тёрке': 'coarsely grated',
        'Соус мисо': 'Miso sauce',
        'для подачи': 'for serving',
        'Смешать муку и какао, выпекать 25 минут при 180 °C.':
            'Mix flour and cocoa, bake 25 minutes at 180 °C.',
        'Не открывайте духовку первые 15 минут':
            'Do not open the oven for the first 15 minutes',
      };

      final mockClient = MockClient((req) async {
        final q = req.url.queryParameters['q'] ?? '';
        final parts = q.split('\n###\n');
        final translated = parts.map((p) => fakeMap[p.trim()] ?? p).join('\n###\n');
        final body = jsonEncode([
          [
            [translated, q, null, null, 1],
          ],
        ]);
        return http.Response.bytes(
          utf8.encode(body),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });

      final svc = FreeTranslationService(client: mockClient);
      final out = await svc.translateRecipe(recipe, targetLocale: 'en');
      expect(out, isNotNull);
      expect(out!.title, 'Zucchini Brownies');
      expect(out.description, 'Tender chocolate dessert');
      expect(out.ingredients[0].name, 'Zucchini');
      expect(out.ingredients[0].unit, 'g');
      expect(out.ingredients[0].note, 'coarsely grated');
      expect(out.ingredients[0].coldLossPercent, 12);
      expect(out.ingredients[1].note, 'for serving');
      expect(out.ingredients[1].subRecipeId, 'prep_miso');
      expect(out.steps[0].instruction, contains('Mix flour and cocoa'));
      expect(out.steps[0].timerSeconds, 1500);
      expect(out.steps[0].tip, contains('Do not open the oven'));

      // Also verify offline note fallback translates common culinary notes
      final offline = UnitConverterService.translateIngredientsOffline(
        recipe,
        targetLocale: 'en',
      );
      expect(offline.ingredients[1].note, 'for serving');
      expect(offline.ingredients[0].note, contains('coarsely grated'));
    });
  });
}
